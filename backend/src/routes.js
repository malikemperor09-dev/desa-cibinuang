'use strict';

const crypto = require('node:crypto');
const config = require('./config');
const {
  getDb,
  generateSecurePin,
  generateSecureReferenceCode,
  createDatabaseBackup,
  listDatabaseBackups,
} = require('./db');
const { hashPassword, verifyPassword, signToken, extractBearerUser } = require('./auth');
const {
  setCorsHeaders,
  checkRateLimit,
  getClientIp,
  sendJson,
  sendError,
  parseRequestBody,
  saveImageBuffer,
  saveBase64Image,
  serveUploadedFile,
  deleteUploadedFile,
  haversineMeters,
  formatIndonesianDate,
} = require('./utils');

const VALID_SURAT_STATUS = ['Menunggu', 'Proses', 'Siap', 'Selesai', 'Ditolak'];
const VALID_PENGADUAN_STATUS = ['Menunggu', 'Diproses', 'Ditindaklanjuti', 'Selesai', 'Ditolak'];
const VALID_PEM_LEVEL = ['top', 'mid', 'sub'];
const VALID_KEHADIRAN_STATUS = [
  'Hadir',
  'Terlambat',
  'Izin',
  'Sakit',
  'Cuti',
  'Dinas Luar',
  'Libur',
  'Belum Hadir',
];

function nowLocalIso(date = new Date()) {
  const pad = (n) => String(n).padStart(2, '0');
  return (
    `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ` +
    `${pad(date.getHours())}:${pad(date.getMinutes())}:${pad(date.getSeconds())}`
  );
}

function todayLocalYmd(date = new Date()) {
  const pad = (n) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

function parseHistoryJson(raw) {
  try {
    const arr = JSON.parse(raw || '[]');
    return Array.isArray(arr) ? arr : [];
  } catch {
    return [];
  }
}

function formatProfilRow(row) {
  if (!row) return null;
  let statistik = [];
  try {
    statistik = JSON.parse(row.statistik_json || '[]');
  } catch {
    statistik = [];
  }
  return {
    id: row.id,
    nama_desa: row.nama_desa,
    kecamatan: row.kecamatan,
    kabupaten: row.kabupaten,
    provinsi: row.provinsi,
    email: row.email,
    telepon: row.telepon,
    alamat: row.alamat,
    sejarah: row.sejarah,
    visi: row.visi,
    misi: row.misi,
    batas_utara: row.batas_utara,
    batas_selatan: row.batas_selatan,
    batas_barat: row.batas_barat,
    batas_timur: row.batas_timur,
    latitude: row.latitude,
    longitude: row.longitude,
    batas_wilayah: {
      utara: row.batas_utara,
      selatan: row.batas_selatan,
      barat: row.batas_barat,
      timur: row.batas_timur,
    },
    koordinat: {
      latitude: row.latitude,
      longitude: row.longitude,
    },
    statistik,
    updated_at: row.updated_at,
  };
}

function formatLembagaRow(row) {
  if (!row) return null;
  let pengurus = [];
  try {
    pengurus = JSON.parse(row.pengurus_json || '[]');
  } catch {
    pengurus = [];
  }
  return {
    id: row.id,
    nama: row.nama,
    pimpinan: row.pimpinan,
    deskripsi: row.deskripsi,
    pengurus,
    urutan: row.urutan,
    created_at: row.created_at,
  };
}

function formatTanggalIndoFromIso(isoStr) {
  if (!isoStr) return '';
  const safe = String(isoStr).replace(' ', 'T');
  const d = new Date(safe);
  if (Number.isNaN(d.getTime())) return String(isoStr);
  return formatIndonesianDate(d);
}

function requireAuth(req, res) {
  const user = extractBearerUser(req);
  if (!user) {
    sendError(res, 401, 'Silakan login terlebih dahulu (token tidak valid atau kedaluwarsa).');
    return null;
  }
  return user;
}

function requireAdmin(req, res) {
  const user = requireAuth(req, res);
  if (!user) return null;
  if (user.role !== 'admin') {
    sendError(res, 403, 'Akses ditolak. Hanya administrator desa yang memiliki izin ini.');
    return null;
  }
  return user;
}

function parseFotoFromRequest(fields, files, prefix) {
  if (files && files.foto && files.foto.buffer && files.foto.buffer.length > 0) {
    return saveImageBuffer(files.foto.buffer, prefix);
  }
  if (fields && fields.foto_base64) {
    return saveBase64Image(fields.foto_base64, prefix);
  }
  return null;
}

// ==================== QR ROTATING TOKEN CRYPTO ====================

function buildRotatingQrToken(sessionRow, nowSec = Math.floor(Date.now() / 1000)) {
  const rotSec = Math.max(15, Number(sessionRow.rotation_seconds || 60));
  const slot = Math.floor(nowSec / rotSec);
  const sig = crypto
    .createHmac('sha256', sessionRow.session_secret)
    .update(`${sessionRow.session_code}:${slot}`)
    .digest('hex')
    .slice(0, 32);
  const nextSlotAtSec = (slot + 1) * rotSec;
  return {
    qr_token: `CBNQR.${sessionRow.session_code}.${slot}.${sig}`,
    slot,
    rotates_in_seconds: Math.max(1, nextSlotAtSec - nowSec),
    rotation_seconds: rotSec,
  };
}

function verifyRotatingQrToken(qrTokenRaw, sessionRow, nowSec = Math.floor(Date.now() / 1000)) {
  if (!qrTokenRaw || typeof qrTokenRaw !== 'string') {
    return { valid: false, reason: 'INVALID_FORMAT' };
  }
  const parts = qrTokenRaw.trim().split('.');
  if (parts.length !== 4 || parts[0] !== 'CBNQR') {
    return { valid: false, reason: 'INVALID_FORMAT' };
  }
  const [, code, slotStr, sigHex] = parts;
  if (code !== sessionRow.session_code || !/^\d+$/.test(slotStr) || !/^[0-9a-f]{32}$/i.test(sigHex)) {
    return { valid: false, reason: 'INVALID_TOKEN' };
  }
  const slot = Number(slotStr);
  const rotSec = Math.max(15, Number(sessionRow.rotation_seconds || 60));
  const currentSlot = Math.floor(nowSec / rotSec);

  // Allow current slot and 1 immediate previous slot to prevent scan race condition on rotation boundary,
  // while rejecting old screenshots (> ~60-120s old).
  if (slot > currentSlot || currentSlot - slot > 1) {
    return { valid: false, reason: 'SCREENSHOT_EXPIRED' };
  }

  const expectedSig = crypto
    .createHmac('sha256', sessionRow.session_secret)
    .update(`${sessionRow.session_code}:${slot}`)
    .digest('hex')
    .slice(0, 32);

  const a = Buffer.from(sigHex.toLowerCase(), 'utf8');
  const b = Buffer.from(expectedSig.toLowerCase(), 'utf8');
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
    return { valid: false, reason: 'INVALID_SIGNATURE' };
  }
  return { valid: true };
}

function computeLatenessMinutes(jamBatasTepat, scanDate = new Date()) {
  if (!jamBatasTepat || !/^\d{2}:\d{2}$/.test(jamBatasTepat)) return 0;
  const [hh, mm] = jamBatasTepat.split(':').map(Number);
  const threshold = new Date(scanDate);
  threshold.setHours(hh, mm, 0, 0);
  const diffMs = scanDate.getTime() - threshold.getTime();
  if (diffMs <= 60 * 1000) return 0;
  return Math.floor(diffMs / 60000);
}

function syncExpiredQrSessions(db, nowSec = Math.floor(Date.now() / 1000)) {
  db.prepare(`
    UPDATE qr_absensi_sessions
    SET is_active = 0,
        ended_at_epoch = COALESCE(ended_at_epoch, expires_at_epoch),
        ended_at = COALESCE(ended_at, datetime('now', 'localtime'))
    WHERE is_active = 1 AND expires_at_epoch <= ?
  `).run(nowSec);
}

function formatQrSessionPayload(db, sessionRow, nowSec = Math.floor(Date.now() / 1000)) {
  if (!sessionRow) return null;
  const isExpired = nowSec >= Number(sessionRow.expires_at_epoch);
  const isActive = sessionRow.is_active === 1 && !isExpired;
  const scanRows = db
    .prepare(`
      SELECT a.id, a.user_id, a.jenis, a.waktu_absen, a.status_kehadiran, a.terlambat_menit,
             u.full_name, u.jabatan, u.nipd
      FROM absensi a
      JOIN users u ON u.id = a.user_id
      WHERE a.qr_session_id = ?
      ORDER BY a.id DESC
    `)
    .all(sessionRow.id);

  const totalEligible = db
    .prepare('SELECT COUNT(*) AS c FROM users WHERE aktif = 1')
    .get().c;

  const tokenInfo = isActive ? buildRotatingQrToken(sessionRow, nowSec) : null;

  return {
    id: sessionRow.id,
    session_code: sessionRow.session_code,
    judul_sesi: sessionRow.judul_sesi,
    jenis: sessionRow.jenis,
    tanggal: sessionRow.tanggal,
    jam_batas_tepat: sessionRow.jam_batas_tepat,
    durasi_jam: sessionRow.durasi_jam,
    is_active: isActive,
    created_at: sessionRow.created_at,
    ended_at: sessionRow.ended_at,
    starts_at_epoch: sessionRow.starts_at_epoch,
    expires_at_epoch: sessionRow.expires_at_epoch,
    server_now_epoch: nowSec,
    remaining_seconds: isActive
      ? Math.max(0, Number(sessionRow.expires_at_epoch) - nowSec)
      : 0,
    qr_token: tokenInfo ? tokenInfo.qr_token : null,
    rotates_in_seconds: tokenInfo ? tokenInfo.rotates_in_seconds : 0,
    rotation_seconds: sessionRow.rotation_seconds,
    hadir_count: scanRows.length,
    total_perangkat_aktif: totalEligible,
    attendees: scanRows,
  };
}

function escapeCsvCell(val) {
  const s = String(val ?? '');
  if (s.includes(',') || s.includes('"') || s.includes('\n')) {
    return `"${s.replace(/"/g, '""')}"`;
  }
  return s;
}

// ==================== PRIVACY SANITIZER FOR CITIZEN TRACKING ====================

function sanitizeSuratForTracking(row) {
  return {
    jenis_dokumen: 'PENGAJUAN_SURAT',
    kode_referensi: row.kode_surat,
    kategori_layanan: row.jenis_surat,
    tanggal_pengajuan: formatTanggalIndoFromIso(row.created_at),
    created_at: row.created_at,
    updated_at: row.updated_at,
    status: row.status,
    tanggapan_resmi: row.catatan_admin || '',
    riwayat: parseHistoryJson(row.riwayat_json),
  };
}

function sanitizePengaduanForTracking(row) {
  return {
    jenis_dokumen: 'PENGADUAN_WARGA',
    kode_referensi: row.kode_laporan,
    kategori_layanan: row.kategori,
    ringkasan_laporan: row.pesan,
    tanggal_pengajuan: formatTanggalIndoFromIso(row.created_at),
    created_at: row.created_at,
    updated_at: row.updated_at,
    status: row.status,
    tanggapan_resmi: row.tanggapan_admin || '',
    riwayat: parseHistoryJson(row.riwayat_json),
  };
}

async function handleRequest(req, res) {
  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const pathname = url.pathname.replace(/\/+$/, '') || '/';
  const method = req.method.toUpperCase();
  const db = getDb();

  // OPTIONS preflight
  if (method === 'OPTIONS') {
    sendJson(res, 204, null);
    return;
  }

  // Static uploads — Protect private citizen complaint photos & staff attendance selfies!
  if (method === 'GET' && pathname.startsWith('/uploads/')) {
    const filename = decodeURIComponent(pathname.slice('/uploads/'.length));
    const isPrivateUpload =
      filename.startsWith('pengaduan_') || filename.startsWith('absensi_');
    if (isPrivateUpload) {
      const authUser = extractBearerUser(req);
      // Allow token via query param `?token=` ONLY for authenticated admin/perangkat image previews in Flutter Image.network
      const queryToken = (url.searchParams.get('token') || '').trim();
      const { verifyToken } = require('./auth');
      const tokenUser = authUser || (queryToken ? verifyToken(queryToken) : null);
      if (!tokenUser) {
        return sendError(
          res,
          403,
          'Dokumen/foto bersifat privat dan hanya dapat diakses oleh petugas berwenang.'
        );
      }
    }
    serveUploadedFile(res, filename);
    return;
  }

  // Health check & App release info (for Android APK download metadata in Footer)
  if (method === 'GET' && (pathname === '/api/health' || pathname === '/')) {
    return sendJson(res, 200, {
      success: true,
      service: 'Desa Cibinuang API',
      status: 'ok',
      timestamp: new Date().toISOString(),
    });
  }

  if (method === 'GET' && pathname === '/api/app-release') {
    const fs = require('node:fs');
    const path = require('node:path');
    const apkPath = path.resolve(config.uploadDir, 'desa-cibinuang-release.apk');
    const envApkUrl = (process.env.ANDROID_APK_URL || '').trim();
    if (envApkUrl) {
      return sendJson(res, 200, {
        success: true,
        data: {
          available: true,
          version: process.env.ANDROID_APK_VERSION || '1.0.0+1',
          size_label: process.env.ANDROID_APK_SIZE || '',
          download_url: envApkUrl,
        },
      });
    }
    if (fs.existsSync(apkPath)) {
      const stat = fs.statSync(apkPath);
      const mb = (stat.size / (1024 * 1024)).toFixed(1);
      return sendJson(res, 200, {
        success: true,
        data: {
          available: true,
          version: '1.0.0 (Build 1)',
          size_bytes: stat.size,
          size_label: `${mb} MB`,
          download_url: '/downloads/desa-cibinuang-release.apk',
        },
      });
    }
    return sendJson(res, 200, {
      success: true,
      data: {
        available: false,
        version: '1.0.0',
        size_label: '',
        download_url: null,
      },
    });
  }

  if (method === 'GET' && pathname === '/downloads/desa-cibinuang-release.apk') {
    const fs = require('node:fs');
    const path = require('node:path');
    const { setCorsHeaders } = require('./utils');
    const apkPath = path.resolve(config.uploadDir, 'desa-cibinuang-release.apk');
    if (!fs.existsSync(apkPath)) {
      return sendError(res, 404, 'File instalasi APK Android belum tersedia di server.');
    }
    const stat = fs.statSync(apkPath);
    setCorsHeaders(res);
    res.writeHead(200, {
      'Content-Type': 'application/vnd.android.package-archive',
      'Content-Disposition': 'attachment; filename="Desa-Cibinuang-v1.0.0.apk"',
      'Content-Length': stat.size,
      'X-Content-Type-Options': 'nosniff',
    });
    fs.createReadStream(apkPath).pipe(res);
    return;
  }

  // ==================== PUBLIC INFO DESA ====================
  if (method === 'GET' && pathname === '/api/profil') {
    const row = db.prepare('SELECT * FROM profil_desa WHERE id = 1').get();
    return sendJson(res, 200, { success: true, data: formatProfilRow(row) });
  }

  // Public pemerintahan only returns active officials (`aktif = 1`), unless authenticated admin/perangkat requests `?all=1`
  if (method === 'GET' && pathname === '/api/pemerintahan') {
    const includeInactive =
      url.searchParams.get('all') === '1' && Boolean(extractBearerUser(req));
    const search = (url.searchParams.get('q') || '').trim();
    const levelFilter = (url.searchParams.get('level') || '').trim();

    const where = [];
    const params = [];
    if (!includeInactive) {
      where.push('aktif = 1');
    }
    if (VALID_PEM_LEVEL.includes(levelFilter)) {
      where.push('level = ?');
      params.push(levelFilter);
    }
    if (search) {
      where.push('(nama LIKE ? OR jabatan LIKE ? OR deskripsi LIKE ?)');
      params.push(`%${search}%`, `%${search}%`, `%${search}%`);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const rows = db
      .prepare(`SELECT * FROM pemerintahan ${whereSql} ORDER BY urutan ASC, id ASC`)
      .all(...params);
    return sendJson(res, 200, { success: true, data: rows });
  }

  if (method === 'GET' && pathname === '/api/lembaga') {
    const rows = db
      .prepare('SELECT * FROM lembaga ORDER BY urutan ASC, id ASC')
      .all()
      .map(formatLembagaRow);
    return sendJson(res, 200, { success: true, data: rows });
  }

  const lembagaDetailMatch = pathname.match(/^\/api\/lembaga\/(\d+)$/);
  if (method === 'GET' && lembagaDetailMatch) {
    const row = db
      .prepare('SELECT * FROM lembaga WHERE id = ?')
      .get(Number(lembagaDetailMatch[1]));
    if (!row) return sendError(res, 404, 'Lembaga desa tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: formatLembagaRow(row) });
  }

  if (method === 'GET' && pathname === '/api/berita') {
    const limitParam = Number(url.searchParams.get('limit') || 0);
    const search = (url.searchParams.get('q') || '').trim();
    const showAll =
      url.searchParams.get('all') === '1' && Boolean(extractBearerUser(req));

    const where = [];
    const params = [];
    if (!showAll) where.push('is_published = 1');
    if (search) {
      where.push('(judul LIKE ? OR snippet LIKE ? OR isi_lengkap LIKE ?)');
      params.push(`%${search}%`, `%${search}%`, `%${search}%`);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const limitSql =
      limitParam > 0 && Number.isInteger(limitParam)
        ? `LIMIT ${Math.min(limitParam, 100)}`
        : '';
    const rows = db
      .prepare(`SELECT * FROM berita ${whereSql} ORDER BY id DESC ${limitSql}`)
      .all(...params);
    return sendJson(res, 200, { success: true, data: rows });
  }

  const beritaDetailMatch = pathname.match(/^\/api\/berita\/(\d+)$/);
  if (method === 'GET' && beritaDetailMatch) {
    const row = db
      .prepare('SELECT * FROM berita WHERE id = ?')
      .get(Number(beritaDetailMatch[1]));
    if (!row) return sendError(res, 404, 'Berita tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: row });
  }

  if (method === 'GET' && pathname === '/api/agenda') {
    const rows = db.prepare('SELECT * FROM agenda ORDER BY id DESC').all();
    return sendJson(res, 200, { success: true, data: rows });
  }

  if (method === 'GET' && pathname === '/api/jenis-surat') {
    const rows = db
      .prepare('SELECT * FROM jenis_surat WHERE aktif = 1 ORDER BY id ASC')
      .all();
    return sendJson(res, 200, { success: true, data: rows });
  }

  // Public UMKM catalog (active items ordered by `urutan`, or `?all=1` for authenticated admin/perangkat)
  if (method === 'GET' && pathname === '/api/umkm') {
    const includeInactive =
      url.searchParams.get('all') === '1' && Boolean(extractBearerUser(req));
    const search = (url.searchParams.get('q') || '').trim();
    const where = [];
    const params = [];
    if (!includeInactive) where.push('aktif = 1');
    if (search) {
      where.push('(nama LIKE ? OR kategori LIKE ? OR pelaku_usaha LIKE ? OR deskripsi LIKE ?)');
      params.push(`%${search}%`, `%${search}%`, `%${search}%`, `%${search}%`);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const rows = db
      .prepare(`SELECT * FROM umkm ${whereSql} ORDER BY urutan ASC, id ASC`)
      .all(...params);
    return sendJson(res, 200, { success: true, data: rows });
  }

  // Public Galeri Foto / Media Desa
  if (method === 'GET' && pathname === '/api/galeri') {
    const includeInactive =
      url.searchParams.get('all') === '1' && Boolean(extractBearerUser(req));
    const kategori = (url.searchParams.get('kategori') || '').trim();
    const penempatan = (url.searchParams.get('penempatan') || '').trim();
    const search = (url.searchParams.get('q') || '').trim();

    const where = [];
    const params = [];
    if (!includeInactive) where.push('aktif = 1');
    if (kategori && kategori !== 'semua') {
      where.push('kategori = ?');
      params.push(kategori);
    }
    if (penempatan && penempatan !== 'semua') {
      where.push('penempatan = ?');
      params.push(penempatan);
    }
    if (search) {
      where.push('(judul LIKE ? OR deskripsi LIKE ? OR kategori LIKE ?)');
      params.push(`%${search}%`, `%${search}%`, `%${search}%`);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const rows = db
      .prepare(
        `SELECT * FROM galeri_foto ${whereSql} ORDER BY is_featured DESC, urutan ASC, id DESC`
      )
      .all(...params);
    return sendJson(res, 200, { success: true, data: rows });
  }

  // ==================== PRIVACY-BY-DESIGN: PUBLIC TRACKING ENDPOINT ====================
  // Citizen provides `kode_referensi` + `verifikasi` (6-digit PIN OR last 4 digits of NIK/WhatsApp)
  if (method === 'POST' && pathname === '/api/lacak') {
    const clientIp = getClientIp(req);
    const rl = checkRateLimit(`lacak:${clientIp}`, 20, 15 * 60 * 1000);
    if (!rl.allowed) {
      return sendError(
        res,
        429,
        `Terlalu banyak percobaan pelacakan. Silakan coba lagi dalam ${rl.retryAfterSec} detik.`
      );
    }
    const { fields } = await parseRequestBody(req);
    const kode = String(fields.kode_referensi || fields.kode || '')
      .trim()
      .toUpperCase();
    const verifikasi = String(fields.verifikasi || fields.pin || '')
      .trim()
      .replace(/\s+/g, '');

    if (!kode || !verifikasi) {
      return sendError(
        res,
        400,
        'Kode referensi dan PIN pelacakan (atau 4 digit terakhir NIK/No. WA) wajib diisi.'
      );
    }

    // Never allow numeric database ID lookup here to prevent IDOR enumeration
    if (/^\d+$/.test(kode)) {
      return sendError(res, 404, 'Kode referensi tidak ditemukan atau verifikasi tidak cocok.');
    }

    const suratRow = db
      .prepare('SELECT * FROM pengajuan_surat WHERE UPPER(kode_surat) = ?')
      .get(kode);

    if (suratRow) {
      const pinMatch = suratRow.pin_lacak && verifikasi === String(suratRow.pin_lacak);
      const nikTailMatch =
        verifikasi.length >= 4 &&
        String(suratRow.nik || '').endsWith(verifikasi) &&
        verifikasi.length <= 16;
      const waDigits = String(suratRow.no_wa || '').replace(/\D/g, '');
      const waTailMatch =
        verifikasi.length >= 4 &&
        waDigits.length >= 4 &&
        waDigits.endsWith(verifikasi.replace(/\D/g, ''));

      if (!pinMatch && !nikTailMatch && !waTailMatch) {
        return sendError(
          res,
          403,
          'Verifikasi kepemilikan tidak cocok. Pastikan Kode Referensi dan PIN Pelacakan benar.'
        );
      }
      return sendJson(res, 200, {
        success: true,
        data: sanitizeSuratForTracking(suratRow),
      });
    }

    const pengaduanRow = db
      .prepare('SELECT * FROM pengaduan WHERE UPPER(kode_laporan) = ?')
      .get(kode);

    if (pengaduanRow) {
      const pinMatch =
        pengaduanRow.pin_lacak && verifikasi === String(pengaduanRow.pin_lacak);
      const waDigits = String(pengaduanRow.no_wa || '').replace(/\D/g, '');
      const waTailMatch =
        verifikasi.length >= 4 &&
        waDigits.length >= 4 &&
        waDigits.endsWith(verifikasi.replace(/\D/g, ''));

      if (!pinMatch && !waTailMatch) {
        return sendError(
          res,
          403,
          'Verifikasi kepemilikan tidak cocok. Pastikan Kode Referensi dan PIN Pelacakan benar.'
        );
      }
      return sendJson(res, 200, {
        success: true,
        data: sanitizePengaduanForTracking(pengaduanRow),
      });
    }

    return sendError(
      res,
      404,
      'Laporan atau permohonan dengan kode referensi tersebut tidak ditemukan.'
    );
  }

  // ==================== LAYANAN MANDIRI / SURAT (PRIVACY ENFORCED) ====================
  // Listing all citizen letter requests is STRICTLY RESTRICTED to authenticated Admin/Perangkat
  if (method === 'GET' && pathname === '/api/surat') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const statusFilter = (url.searchParams.get('status') || '').trim();
    const kodeFilter = (url.searchParams.get('kode') || '').trim();

    const where = [];
    const params = [];
    if (statusFilter) {
      where.push('status = ?');
      params.push(statusFilter);
    }
    if (kodeFilter) {
      where.push('UPPER(kode_surat) = UPPER(?)');
      params.push(kodeFilter);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const rows = db
      .prepare(`SELECT * FROM pengajuan_surat ${whereSql} ORDER BY id DESC`)
      .all(...params)
      .map((r) => ({
        ...r,
        riwayat: parseHistoryJson(r.riwayat_json),
        tanggal_label: formatTanggalIndoFromIso(r.created_at),
      }));
    return sendJson(res, 200, { success: true, data: rows });
  }

  const suratKodeMatch = pathname.match(/^\/api\/surat\/([^/]+)$/);
  if (method === 'GET' && suratKodeMatch) {
    // Direct lookup by ID or code without PIN requires authentication (prevents IDOR!)
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const param = decodeURIComponent(suratKodeMatch[1]);
    const row = /^\d+$/.test(param)
      ? db.prepare('SELECT * FROM pengajuan_surat WHERE id = ?').get(Number(param))
      : db
          .prepare('SELECT * FROM pengajuan_surat WHERE UPPER(kode_surat) = UPPER(?)')
          .get(param);
    if (!row) return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');
    return sendJson(res, 200, {
      success: true,
      data: {
        ...row,
        riwayat: parseHistoryJson(row.riwayat_json),
        tanggal_label: formatTanggalIndoFromIso(row.created_at),
      },
    });
  }

  if (method === 'POST' && pathname === '/api/surat') {
    const rl = checkRateLimit(`surat:${getClientIp(req)}`, 12, 15 * 60 * 1000);
    if (!rl.allowed) {
      return sendError(
        res,
        429,
        `Batas pengiriman permohonan tercapai. Silakan tunggu ${rl.retryAfterSec} detik.`
      );
    }
    const { fields } = await parseRequestBody(req);
    const jenisSurat = String(fields.jenis_surat || '').trim();
    const namaLengkap = String(fields.nama_lengkap || '').trim();
    const nik = String(fields.nik || '').replace(/\s+/g, '');
    const noWa = String(fields.no_wa || '').trim();
    const keperluan = String(fields.keperluan || '').trim();

    if (!jenisSurat || !namaLengkap || !nik || !noWa || !keperluan) {
      return sendError(
        res,
        400,
        'Semua field (jenis_surat, nama_lengkap, nik, no_wa, keperluan) wajib diisi.'
      );
    }
    if (!/^\d{16}$/.test(nik)) {
      return sendError(res, 400, 'NIK harus berupa 16 digit angka.');
    }

    let kodeSurat = generateSecureReferenceCode('SRT');
    while (
      db.prepare('SELECT id FROM pengajuan_surat WHERE kode_surat = ?').get(kodeSurat)
    ) {
      kodeSurat = generateSecureReferenceCode('SRT');
    }
    const pinLacak = generateSecurePin(6);
    const waktuSekarang = nowLocalIso();
    const initialHistory = JSON.stringify([
      {
        status: 'Proses',
        waktu: waktuSekarang,
        keterangan: 'Permohonan surat berhasil dikirim oleh pemohon.',
      },
    ]);

    const info = db
      .prepare(`
        INSERT INTO pengajuan_surat (
          kode_surat, jenis_surat, nama_lengkap, nik, no_wa, keperluan,
          status, pin_lacak, riwayat_json, created_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, 'Proses', ?, ?, ?, ?)
      `)
      .run(
        kodeSurat,
        jenisSurat,
        namaLengkap,
        nik,
        noWa,
        keperluan,
        pinLacak,
        initialHistory,
        waktuSekarang,
        waktuSekarang
      );

    const created = db
      .prepare('SELECT * FROM pengajuan_surat WHERE id = ?')
      .get(info.lastInsertRowid);

    // Return ONLY non-sensitive confirmation + unique reference code + PIN to the submitter
    return sendJson(res, 201, {
      success: true,
      message: `Permohonan ${jenisSurat} berhasil dikirim.`,
      data: {
        kode_surat: created.kode_surat,
        kode_referensi: created.kode_surat,
        pin_lacak: pinLacak,
        jenis_surat: created.jenis_surat,
        status: created.status,
        tanggal_label: formatTanggalIndoFromIso(created.created_at),
      },
    });
  }

  // ==================== PENGADUAN WARGA (PRIVACY ENFORCED) ====================
  // Listing all citizen complaints is STRICTLY RESTRICTED to authenticated Admin/Perangkat
  if (method === 'GET' && pathname === '/api/pengaduan') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const statusFilter = (url.searchParams.get('status') || '').trim();
    const kodeFilter = (url.searchParams.get('kode') || '').trim();
    const where = [];
    const params = [];
    if (statusFilter) {
      where.push('status = ?');
      params.push(statusFilter);
    }
    if (kodeFilter) {
      where.push('UPPER(kode_laporan) = UPPER(?)');
      params.push(kodeFilter);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const rows = db
      .prepare(`SELECT * FROM pengaduan ${whereSql} ORDER BY id DESC`)
      .all(...params)
      .map((r) => ({
        ...r,
        riwayat: parseHistoryJson(r.riwayat_json),
        tanggal_label: formatTanggalIndoFromIso(r.created_at),
      }));
    return sendJson(res, 200, { success: true, data: rows });
  }

  const pengaduanKodeMatch = pathname.match(/^\/api\/pengaduan\/([^/]+)$/);
  if (method === 'GET' && pengaduanKodeMatch) {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const param = decodeURIComponent(pengaduanKodeMatch[1]);
    const row = /^\d+$/.test(param)
      ? db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(Number(param))
      : db
          .prepare('SELECT * FROM pengaduan WHERE UPPER(kode_laporan) = UPPER(?)')
          .get(param);
    if (!row) return sendError(res, 404, 'Laporan pengaduan tidak ditemukan.');
    return sendJson(res, 200, {
      success: true,
      data: {
        ...row,
        riwayat: parseHistoryJson(row.riwayat_json),
        tanggal_label: formatTanggalIndoFromIso(row.created_at),
      },
    });
  }

  if (method === 'POST' && pathname === '/api/pengaduan') {
    const rl = checkRateLimit(`pengaduan:${getClientIp(req)}`, 12, 15 * 60 * 1000);
    if (!rl.allowed) {
      return sendError(
        res,
        429,
        `Batas pengiriman pengaduan tercapai. Silakan tunggu ${rl.retryAfterSec} detik.`
      );
    }
    const { fields, files } = await parseRequestBody(req);
    const kategori = String(fields.kategori || '').trim();
    const pesan = String(fields.pesan || '').trim();
    const namaPelapor = String(fields.nama_pelapor || 'Warga Desa Cibinuang').trim();
    const noWa = fields.no_wa ? String(fields.no_wa).trim() : null;

    if (!kategori || !pesan) {
      return sendError(res, 400, 'Kategori dan isi laporan pengaduan wajib diisi.');
    }

    const fotoUrl = parseFotoFromRequest(fields, files, 'pengaduan');
    let kodeLaporan = generateSecureReferenceCode('ADU');
    while (
      db.prepare('SELECT id FROM pengaduan WHERE kode_laporan = ?').get(kodeLaporan)
    ) {
      kodeLaporan = generateSecureReferenceCode('ADU');
    }
    const pinLacak = generateSecurePin(6);
    const waktuSekarang = nowLocalIso();
    const initialHistory = JSON.stringify([
      {
        status: 'Diproses',
        waktu: waktuSekarang,
        keterangan: 'Laporan masyarakat diterima dan menunggu verifikasi petugas desa.',
      },
    ]);

    const info = db
      .prepare(`
        INSERT INTO pengaduan (
          kode_laporan, kategori, pesan, nama_pelapor, no_wa, foto_url,
          status, pin_lacak, riwayat_json, created_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, 'Diproses', ?, ?, ?, ?)
      `)
      .run(
        kodeLaporan,
        kategori,
        pesan,
        namaPelapor,
        noWa,
        fotoUrl,
        pinLacak,
        initialHistory,
        waktuSekarang,
        waktuSekarang
      );

    const created = db
      .prepare('SELECT * FROM pengaduan WHERE id = ?')
      .get(info.lastInsertRowid);

    return sendJson(res, 201, {
      success: true,
      message: `Pengaduan berhasil dikirim.`,
      data: {
        kode_laporan: created.kode_laporan,
        kode_referensi: created.kode_laporan,
        pin_lacak: pinLacak,
        kategori: created.kategori,
        status: created.status,
        tanggal_label: formatTanggalIndoFromIso(created.created_at),
      },
    });
  }

  // ==================== AUTH ====================
  if (method === 'POST' && pathname === '/api/auth/login') {
    const rl = checkRateLimit(`login:${getClientIp(req)}`, 10, 15 * 60 * 1000);
    if (!rl.allowed) {
      return sendError(
        res,
        429,
        `Terlalu banyak percobaan login gagal. Coba kembali dalam ${rl.retryAfterSec} detik.`
      );
    }
    const { fields } = await parseRequestBody(req);
    const username = String(fields.username || '').trim();
    const password = String(fields.password || '');

    if (!username || !password) {
      return sendError(res, 400, 'Username/NIPD dan password wajib diisi.');
    }

    const user = db
      .prepare('SELECT * FROM users WHERE (username = ? OR nipd = ?) AND aktif = 1')
      .get(username, username);

    if (!user || !verifyPassword(password, user.password_hash)) {
      return sendError(res, 401, 'Username atau Password salah.');
    }

    const token = signToken({
      sub: user.id,
      username: user.username,
      full_name: user.full_name,
      jabatan: user.jabatan,
      role: user.role,
    });

    return sendJson(res, 200, {
      success: true,
      message: 'Login berhasil.',
      data: {
        token,
        user: {
          id: user.id,
          username: user.username,
          nipd: user.nipd,
          full_name: user.full_name,
          jabatan: user.jabatan,
          role: user.role,
        },
        office: config.office,
      },
    });
  }

  if (method === 'GET' && pathname === '/api/auth/me') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const user = db
      .prepare(
        'SELECT id, username, nipd, full_name, jabatan, role, aktif, created_at FROM users WHERE id = ?'
      )
      .get(authUser.sub);
    if (!user) return sendError(res, 404, 'User tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: { user, office: config.office } });
  }

  if (method === 'POST' && pathname === '/api/auth/change-password') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const { fields } = await parseRequestBody(req);
    const oldPassword = String(fields.old_password || '');
    const newPassword = String(fields.new_password || '');
    if (!oldPassword || !newPassword) {
      return sendError(res, 400, 'Kata sandi lama dan kata sandi baru wajib diisi.');
    }
    if (newPassword.length < 8) {
      return sendError(res, 400, 'Kata sandi baru minimal harus 8 karakter.');
    }
    const dbUser = db.prepare('SELECT * FROM users WHERE id = ?').get(authUser.sub);
    if (!dbUser || !verifyPassword(oldPassword, dbUser.password_hash)) {
      return sendError(res, 401, 'Kata sandi lama tidak sesuai.');
    }
    db.prepare(
      "UPDATE users SET password_hash = ?, updated_at = datetime('now', 'localtime') WHERE id = ?"
    ).run(hashPassword(newPassword), dbUser.id);
    return sendJson(res, 200, {
      success: true,
      message: 'Kata sandi akun berhasil diperbarui.',
    });
  }

  // ==================== QR CODE ABSENSI (PERANGKAT SCAN & ADMIN SESSION MGMT) ====================

  // Admin: Get active QR session + recent session history
  if (method === 'GET' && pathname === '/api/admin/qr-absensi/active') {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    const nowSec = Math.floor(Date.now() / 1000);
    syncExpiredQrSessions(db, nowSec);

    const activeRow = db
      .prepare(
        'SELECT * FROM qr_absensi_sessions WHERE is_active = 1 AND expires_at_epoch > ? ORDER BY id DESC LIMIT 1'
      )
      .get(nowSec);

    const recentSessions = db
      .prepare('SELECT * FROM qr_absensi_sessions ORDER BY id DESC LIMIT 8')
      .all()
      .map((s) => formatQrSessionPayload(db, s, nowSec));

    return sendJson(res, 200, {
      success: true,
      data: {
        active_session: activeRow ? formatQrSessionPayload(db, activeRow, nowSec) : null,
        recent_sessions: recentSessions,
        server_now_epoch: nowSec,
      },
    });
  }

  // Admin: Create a new QR Attendance Session (duration 8 to 12 hours, default 8 hours)
  if (method === 'POST' && pathname === '/api/admin/qr-absensi/sessions') {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    const { fields } = await parseRequestBody(req);
    const durasiJamRaw =
      fields.durasi_jam !== undefined ? Number(fields.durasi_jam) : 8;
    if (!Number.isInteger(durasiJamRaw) || durasiJamRaw < 8 || durasiJamRaw > 12) {
      return sendError(
        res,
        400,
        'Durasi masa aktif QR harus bilangan bulat antara 8 sampai 12 jam.'
      );
    }

    const jenis = String(fields.jenis || 'MASUK').trim().toUpperCase();
    if (!['MASUK', 'PULANG'].includes(jenis)) {
      return sendError(res, 400, 'Jenis sesi absensi harus MASUK atau PULANG.');
    }

    const judulSesi =
      String(fields.judul_sesi || `Presensi ${jenis} Perangkat Desa`).trim();
    const jamBatas =
      fields.jam_batas_tepat && /^\d{2}:\d{2}$/.test(String(fields.jam_batas_tepat).trim())
        ? String(fields.jam_batas_tepat).trim()
        : jenis === 'MASUK'
          ? '08:00'
          : '15:30';

    const rotationSeconds = 60;
    const now = new Date();
    const nowSec = Math.floor(now.getTime() / 1000);
    const expiresSec = nowSec + durasiJamRaw * 3600;
    const tanggal = todayLocalYmd(now);
    const waktuStr = nowLocalIso(now);

    // End any currently active session first so only one active QR session runs per period
    db.prepare(`
      UPDATE qr_absensi_sessions
      SET is_active = 0, ended_at_epoch = ?, ended_at = ?
      WHERE is_active = 1
    `).run(nowSec, waktuStr);

    const sessionCode = `SES-${now.getFullYear()}${String(now.getMonth() + 1).padStart(2, '0')}${String(now.getDate()).padStart(2, '0')}-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;
    const sessionSecret = crypto.randomBytes(32).toString('hex');

    const info = db
      .prepare(`
        INSERT INTO qr_absensi_sessions (
          session_code, session_secret, judul_sesi, jenis, tanggal, jam_batas_tepat,
          durasi_jam, rotation_seconds, created_by, starts_at_epoch, expires_at_epoch,
          is_active, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
      `)
      .run(
        sessionCode,
        sessionSecret,
        judulSesi,
        jenis,
        tanggal,
        jamBatas,
        durasiJamRaw,
        rotationSeconds,
        admin.sub,
        nowSec,
        expiresSec,
        waktuStr
      );

    const createdRow = db
      .prepare('SELECT * FROM qr_absensi_sessions WHERE id = ?')
      .get(info.lastInsertRowid);

    return sendJson(res, 201, {
      success: true,
      message: `Sesi QR Absensi (${durasiJamRaw} jam) berhasil diaktifkan.`,
      data: formatQrSessionPayload(db, createdRow, nowSec),
    });
  }

  // Admin: Manually end active QR session
  const endQrMatch = pathname.match(/^\/api\/admin\/qr-absensi\/sessions\/(\d+)\/end$/);
  if (method === 'POST' && endQrMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    const id = Number(endQrMatch[1]);
    const existing = db
      .prepare('SELECT * FROM qr_absensi_sessions WHERE id = ?')
      .get(id);
    if (!existing) return sendError(res, 404, 'Sesi QR tidak ditemukan.');

    const now = new Date();
    const nowSec = Math.floor(now.getTime() / 1000);
    db.prepare(`
      UPDATE qr_absensi_sessions
      SET is_active = 0, ended_at_epoch = ?, ended_at = ?
      WHERE id = ?
    `).run(nowSec, nowLocalIso(now), id);

    const updated = db
      .prepare('SELECT * FROM qr_absensi_sessions WHERE id = ?')
      .get(id);

    return sendJson(res, 200, {
      success: true,
      message: 'Sesi QR Absensi telah diakhiri secara manual.',
      data: formatQrSessionPayload(db, updated, nowSec),
    });
  }

  // Perangkat Desa / Authenticated Staff: Scan QR Code to record attendance
  // Supports BOTH:
  // 1. NEW Permanent Unique Staff QR (`CBNSTF.<qr_uid>.<random_secret>`) + 12-hour Work Session!
  // 2. Legacy Session QR (`CBNQR....`) preserved for backwards compatibility.
  if (method === 'POST' && pathname === '/api/absensi/scan-qr') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const dbUser = db
      .prepare('SELECT * FROM users WHERE id = ?')
      .get(authUser.sub);
    if (!dbUser || dbUser.aktif !== 1) {
      return sendError(
        res,
        403,
        'Akun tidak memiliki izin presensi atau berstatus nonaktif.',
        { code: 'NO_PERMISSION' }
      );
    }

    const { fields } = await parseRequestBody(req);
    const qrToken = String(fields.qr_token || '').trim();
    const catatan = fields.catatan ? String(fields.catatan).trim() : null;

    // ==================== NEW SYSTEM: PERMANENT UNIQUE STAFF QR + 12H WORK SESSION ====================
    if (qrToken.startsWith('CBNSTF.')) {
      const now = new Date();
      const nowSec = Math.floor(now.getTime() / 1000);

      // Sync any expired work sessions (`expires_at_epoch <= nowSec`) so QR can start a new session cleanly
      db.prepare(`
        UPDATE absensi_sesi_kerja
        SET is_active = 0, ended_at_epoch = COALESCE(ended_at_epoch, expires_at_epoch)
        WHERE is_active = 1 AND expires_at_epoch <= ?
      `).run(nowSec);

      const qrRow = db
        .prepare('SELECT * FROM perangkat_qr_codes WHERE qr_token = ?')
        .get(qrToken);

      if (!qrRow) {
        return sendError(
          res,
          400,
          'QR Code tidak terdaftar atau sudah diganti dengan QR baru.',
          { code: 'INVALID_QR' }
        );
      }

      // Identity Ownership Enforcement: QR A CANNOT be scanned by Account B!
      if (Number(qrRow.user_id) !== Number(dbUser.id)) {
        return sendError(
          res,
          403,
          `Akses ditolak! QR Code ini terdaftar atas nama "${qrRow.label_nama}" dan tidak dapat digunakan oleh akun "${dbUser.full_name}". Gunakan QR milik Anda sendiri.`,
          { code: 'QR_OWNER_MISMATCH' }
        );
      }

      if (Number(qrRow.is_active) !== 1) {
        return sendError(
          res,
          403,
          'QR Code Anda sedang berstatus nonaktif. Hubungi Administrator Desa untuk mengaktifkan kembali.',
          { code: 'QR_DISABLED' }
        );
      }

      // Check if this official still has an ACTIVE work session (< 12 hours elapsed)
      const activeWorkSession = db
        .prepare(`
          SELECT * FROM absensi_sesi_kerja
          WHERE user_id = ? AND is_active = 1 AND expires_at_epoch > ?
          ORDER BY id DESC LIMIT 1
        `)
        .get(dbUser.id, nowSec);

      if (activeWorkSession) {
        const remSec = Number(activeWorkSession.expires_at_epoch) - nowSec;
        const remHours = Math.floor(remSec / 3600);
        const remMins = Math.ceil((remSec % 3600) / 60);
        return sendError(
          res,
          409,
          `Sesi kerja Anda masih aktif (mulai ${activeWorkSession.waktu_mulai}, berakhir ${activeWorkSession.waktu_berakhir} — sisa ${remHours} jam ${remMins} menit). QR tetap sama dan dapat dipindai kembali setelah sesi 12 jam berakhir.`,
          {
            code: 'ALREADY_ATTENDED',
            session_uid: activeWorkSession.session_uid,
            waktu_mulai: activeWorkSession.waktu_mulai,
            waktu_berakhir: activeWorkSession.waktu_berakhir,
            remaining_seconds: remSec,
          }
        );
      }

      // Load configurable work session duration (default 12 hours) & work start rule
      const cfg =
        db.prepare('SELECT * FROM pengaturan_absensi WHERE id = 1').get() || {
          durasi_sesi_jam: 12,
          jam_masuk_baku: '08:00',
          toleransi_menit: 15,
        };
      const durasiJam = Number(cfg.durasi_sesi_jam || 12);
      const rawLate = computeLatenessMinutes(cfg.jam_masuk_baku || '08:00', now);
      const terlambatMenit =
        rawLate > Number(cfg.toleransi_menit || 0) ? rawLate : 0;
      const statusKehadiran = terlambatMenit > 0 ? 'Terlambat' : 'Hadir';

      const tanggalMulai = todayLocalYmd(now);
      const waktuMulai = nowLocalIso(now);
      const endDate = new Date(now.getTime() + durasiJam * 3600 * 1000);
      const waktuBerakhir = nowLocalIso(endDate);
      const expiresSec = nowSec + durasiJam * 3600;
      const sessionUid = `WRK-${tanggalMulai.replace(/-/g, '')}-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;

      // 1. Insert attendance record (`absensi`) preserving full history compatibility
      const absInfo = db
        .prepare(`
          INSERT INTO absensi (
            user_id, jenis, latitude, longitude, jarak_meter, lokasi_valid,
            foto_url, catatan, metode, perangkat_qr_id, tanggal,
            status_kehadiran, terlambat_menit, waktu_absen
          )
          VALUES (?, 'MASUK', ?, ?, 0, 1, NULL, ?, 'QR_PERMANEN', ?, ?, ?, ?, ?)
        `)
        .run(
          dbUser.id,
          config.office.lat,
          config.office.lng,
          catatan,
          qrRow.id,
          tanggalMulai,
          statusKehadiran,
          terlambatMenit,
          waktuMulai
        );

      // 2. Insert 12-hour Work Session (`absensi_sesi_kerja`)
      const sesInfo = db
        .prepare(`
          INSERT INTO absensi_sesi_kerja (
            session_uid, user_id, qr_id, absensi_id, tanggal_mulai,
            waktu_mulai, waktu_berakhir, starts_at_epoch, expires_at_epoch,
            durasi_jam, status_kehadiran, terlambat_menit, is_active, created_at
          )
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
        `)
        .run(
          sessionUid,
          dbUser.id,
          qrRow.id,
          absInfo.lastInsertRowid,
          tanggalMulai,
          waktuMulai,
          waktuBerakhir,
          nowSec,
          expiresSec,
          durasiJam,
          statusKehadiran,
          terlambatMenit,
          waktuMulai
        );

      db.prepare('UPDATE absensi SET work_session_id = ? WHERE id = ?').run(
        sesInfo.lastInsertRowid,
        absInfo.lastInsertRowid
      );

      // 3. Sync daily attendance summary (`absensi_status_harian`)
      db.prepare(`
        INSERT INTO absensi_status_harian (user_id, tanggal, status, keterangan, updated_by, updated_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, tanggal) DO UPDATE SET
          status = excluded.status,
          keterangan = excluded.keterangan,
          updated_at = excluded.updated_at
      `).run(
        dbUser.id,
        tanggalMulai,
        statusKehadiran,
        `Sesi Kerja ${durasiJam} Jam (${sessionUid})`,
        dbUser.id,
        waktuMulai
      );

      return sendJson(res, 201, {
        success: true,
        message: `Presensi QR berhasil! Sesi kerja aktif selama ${durasiJam} jam.`,
        data: {
          id: absInfo.lastInsertRowid,
          code: 'SUCCESS',
          session_uid: sessionUid,
          judul_sesi: `Sesi Kerja ${durasiJam} Jam (${sessionUid})`,
          full_name: dbUser.full_name,
          jabatan: dbUser.jabatan,
          nipd: dbUser.nipd,
          metode: 'QR_PERMANEN',
          status_kehadiran: statusKehadiran,
          terlambat_menit: terlambatMenit,
          waktu_absen: waktuMulai,
          waktu_mulai: waktuMulai,
          waktu_berakhir: waktuBerakhir,
          durasi_jam: durasiJam,
          starts_at_epoch: nowSec,
          expires_at_epoch: expiresSec,
        },
      });
    }

    if (!qrToken || !qrToken.startsWith('CBNQR.')) {
      return sendError(res, 400, 'QR Code tidak valid atau bukan QR Presensi Desa Cibinuang.', {
        code: 'INVALID_QR',
      });
    }

    const parts = qrToken.split('.');
    if (parts.length !== 4) {
      return sendError(res, 400, 'Format QR Code tidak dikenali.', {
        code: 'INVALID_QR',
      });
    }

    const sessionCode = parts[1];
    const now = new Date();
    const nowSec = Math.floor(now.getTime() / 1000);
    syncExpiredQrSessions(db, nowSec);

    const sessionRow = db
      .prepare('SELECT * FROM qr_absensi_sessions WHERE session_code = ?')
      .get(sessionCode);

    if (!sessionRow) {
      return sendError(res, 400, 'QR Code tidak terdaftar pada sistem.', {
        code: 'INVALID_QR',
      });
    }

    if (nowSec < Number(sessionRow.starts_at_epoch)) {
      return sendError(res, 400, 'Sesi absensi belum aktif.', {
        code: 'SESSION_NOT_ACTIVE',
      });
    }

    if (sessionRow.is_active !== 1 || nowSec >= Number(sessionRow.expires_at_epoch)) {
      return sendError(
        res,
        410,
        'QR Code sudah kedaluwarsa atau sesi absensi telah diakhiri.',
        { code: 'QR_EXPIRED' }
      );
    }

    // Validate cryptographic rotating signature
    const verification = verifyRotatingQrToken(qrToken, sessionRow, nowSec);
    if (!verification.valid) {
      const isOldScreenshot = verification.reason === 'SCREENSHOT_EXPIRED';
      return sendError(
        res,
        isOldScreenshot ? 410 : 400,
        isOldScreenshot
          ? 'Token QR telah berputar/kedaluwarsa. Silakan pindai QR terbaru yang tampil di layar Administrator.'
          : 'Tanda tangan keamanan QR Code tidak valid.',
        { code: isOldScreenshot ? 'QR_EXPIRED' : 'INVALID_QR' }
      );
    }

    // Prevent duplicate attendance in the same QR session
    const duplicate = db
      .prepare('SELECT id, waktu_absen FROM absensi WHERE qr_session_id = ? AND user_id = ?')
      .get(sessionRow.id, dbUser.id);
    if (duplicate) {
      return sendError(
        res,
        409,
        `Anda sudah tercatat melakukan absensi pada sesi ini (${duplicate.waktu_absen}).`,
        { code: 'ALREADY_ATTENDED', waktu_absen: duplicate.waktu_absen }
      );
    }

    const terlambatMenit =
      sessionRow.jenis === 'MASUK'
        ? computeLatenessMinutes(sessionRow.jam_batas_tepat, now)
        : 0;
    const statusKehadiran = terlambatMenit > 0 ? 'Terlambat' : 'Hadir';
    const waktuServer = nowLocalIso(now);

    const info = db
      .prepare(`
        INSERT INTO absensi (
          user_id, jenis, latitude, longitude, jarak_meter, lokasi_valid,
          foto_url, catatan, metode, qr_session_id, tanggal,
          status_kehadiran, terlambat_menit, waktu_absen
        )
        VALUES (?, ?, ?, ?, 0, 1, NULL, ?, 'QR', ?, ?, ?, ?, ?)
      `)
      .run(
        dbUser.id,
        sessionRow.jenis,
        config.office.lat,
        config.office.lng,
        catatan,
        sessionRow.id,
        sessionRow.tanggal,
        statusKehadiran,
        terlambatMenit,
        waktuServer
      );

    // Sync daily status table for MASUK scans
    if (sessionRow.jenis === 'MASUK') {
      db.prepare(`
        INSERT INTO absensi_status_harian (user_id, tanggal, status, keterangan, updated_by, updated_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, tanggal) DO UPDATE SET
          status = excluded.status,
          keterangan = excluded.keterangan,
          updated_at = excluded.updated_at
      `).run(
        dbUser.id,
        sessionRow.tanggal,
        statusKehadiran,
        terlambatMenit > 0 ? `Terlambat ${terlambatMenit} menit (Scan QR)` : 'Hadir tepat waktu (Scan QR)',
        dbUser.id,
        waktuServer
      );
    }

    const created = db
      .prepare(`
        SELECT a.*, u.full_name, u.jabatan, u.username, u.nipd
        FROM absensi a
        JOIN users u ON u.id = a.user_id
        WHERE a.id = ?
      `)
      .get(info.lastInsertRowid);

    return sendJson(res, 201, {
      success: true,
      message: `Presensi QR ${sessionRow.jenis} berhasil dicatat (${statusKehadiran}).`,
      data: {
        ...created,
        code: 'SUCCESS',
        judul_sesi: sessionRow.judul_sesi,
      },
    });
  }

  // ==================== ADMIN REKAP ABSENSI (HARIAN, BULANAN, STATUS KELOLA, CSV EXPORT) ====================
  if (method === 'GET' && pathname === '/api/admin/absensi/rekap') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const mode = (url.searchParams.get('mode') || 'harian').trim().toLowerCase();
    const tanggal = (url.searchParams.get('tanggal') || todayLocalYmd()).trim();
    const bulan = (url.searchParams.get('bulan') || tanggal.slice(0, 7)).trim();
    const searchNama = (url.searchParams.get('q') || '').trim().toLowerCase();
    const filterJabatan = (url.searchParams.get('jabatan') || '').trim().toLowerCase();
    const filterStatus = (url.searchParams.get('status') || '').trim();
    const formatOut = (url.searchParams.get('format') || 'json').trim().toLowerCase();

    const staffList = db
      .prepare(
        'SELECT id, username, nipd, full_name, jabatan, role, aktif FROM users WHERE aktif = 1 ORDER BY id ASC'
      )
      .all();

    if (mode === 'bulanan') {
      const monthPattern = `${bulan}-%`;
      const monthScans = db
        .prepare('SELECT * FROM absensi WHERE tanggal LIKE ? ORDER BY waktu_absen ASC')
        .all(monthPattern);
      const monthOverrides = db
        .prepare('SELECT * FROM absensi_status_harian WHERE tanggal LIKE ?')
        .all(monthPattern);

      const rows = staffList
        .filter((u) => {
          if (searchNama && !u.full_name.toLowerCase().includes(searchNama) && !(u.nipd || '').toLowerCase().includes(searchNama)) {
            return false;
          }
          if (filterJabatan && !u.jabatan.toLowerCase().includes(filterJabatan)) {
            return false;
          }
          return true;
        })
        .map((u) => {
          const userScans = monthScans.filter((s) => s.user_id === u.id && s.jenis === 'MASUK');
          const userOverrides = monthOverrides.filter((o) => o.user_id === u.id);
          const scannedDates = new Set(userScans.map((s) => s.tanggal));

          let hadirCount = userScans.filter((s) => s.status_kehadiran === 'Hadir').length;
          let terlambatCount = userScans.filter((s) => s.status_kehadiran === 'Terlambat').length;
          let izinCount = 0;
          let sakitCount = 0;
          let cutiCount = 0;
          let dinasCount = 0;

          for (const ov of userOverrides) {
            if (scannedDates.has(ov.tanggal)) {
              // Override supersedes scan status if admin explicitly changed it
              if (ov.status === 'Izin') izinCount++;
              else if (ov.status === 'Sakit') sakitCount++;
              else if (ov.status === 'Cuti') cutiCount++;
              else if (ov.status === 'Dinas Luar') dinasCount++;
            } else {
              if (ov.status === 'Hadir') hadirCount++;
              else if (ov.status === 'Terlambat') terlambatCount++;
              else if (ov.status === 'Izin') izinCount++;
              else if (ov.status === 'Sakit') sakitCount++;
              else if (ov.status === 'Cuti') cutiCount++;
              else if (ov.status === 'Dinas Luar') dinasCount++;
            }
          }

          return {
            user_id: u.id,
            nipd: u.nipd || '-',
            full_name: u.full_name,
            jabatan: u.jabatan,
            bulan,
            total_hadir: hadirCount + terlambatCount,
            tepat_waktu: hadirCount,
            terlambat: terlambatCount,
            izin: izinCount,
            sakit: sakitCount,
            cuti: cutiCount,
            dinas_luar: dinasCount,
          };
        });

      if (formatOut === 'csv') {
        const header = [
          'NIPD',
          'Nama Perangkat',
          'Jabatan',
          'Bulan',
          'Total Hadir',
          'Tepat Waktu',
          'Terlambat',
          'Izin',
          'Sakit',
          'Cuti',
          'Dinas Luar',
        ];
        const csvLines = [
          header.join(','),
          ...rows.map((r) =>
            [
              r.nipd,
              r.full_name,
              r.jabatan,
              r.bulan,
              r.total_hadir,
              r.tepat_waktu,
              r.terlambat,
              r.izin,
              r.sakit,
              r.cuti,
              r.dinas_luar,
            ]
              .map(escapeCsvCell)
              .join(',')
          ),
        ];
        const csvBody = csvLines.join('\r\n');
        const { setCorsHeaders } = require('./utils');
        setCorsHeaders(res);
        res.writeHead(200, {
          'Content-Type': 'text/csv; charset=utf-8',
          'Content-Disposition': `attachment; filename="Rekap-Bulanan-Absensi-${bulan}.csv"`,
        });
        res.end(csvBody);
        return;
      }

      return sendJson(res, 200, {
        success: true,
        data: {
          mode: 'bulanan',
          bulan,
          rows,
        },
      });
    }

    // Default: Mode Harian
    const dayScans = db
      .prepare('SELECT * FROM absensi WHERE tanggal = ? ORDER BY id ASC')
      .all(tanggal);
    const dayOverrides = db
      .prepare('SELECT * FROM absensi_status_harian WHERE tanggal = ?')
      .all(tanggal);

    let allDailyRows = staffList.map((u) => {
      const masukScan = dayScans.find((s) => s.user_id === u.id && s.jenis === 'MASUK');
      const pulangScan = dayScans.find((s) => s.user_id === u.id && s.jenis === 'PULANG');
      const override = dayOverrides.find((o) => o.user_id === u.id);

      let statusKehadiran = 'Belum Hadir';
      if (override) {
        statusKehadiran = override.status;
      } else if (masukScan) {
        statusKehadiran = masukScan.status_kehadiran || 'Hadir';
      }

      return {
        user_id: u.id,
        nipd: u.nipd || '-',
        full_name: u.full_name,
        jabatan: u.jabatan,
        tanggal,
        waktu_masuk: masukScan ? masukScan.waktu_absen : null,
        waktu_pulang: pulangScan ? pulangScan.waktu_absen : null,
        metode: masukScan ? masukScan.metode : override ? 'ADMIN' : '-',
        status_kehadiran: statusKehadiran,
        terlambat_menit: masukScan ? masukScan.terlambat_menit || 0 : 0,
        keterangan: override
          ? override.keterangan || ''
          : masukScan
            ? masukScan.catatan || ''
            : '',
        foto_url: masukScan ? masukScan.foto_url : null,
      };
    });

    const summary = {
      total_perangkat: allDailyRows.length,
      hadir: allDailyRows.filter(
        (r) => r.status_kehadiran === 'Hadir' || r.status_kehadiran === 'Terlambat'
      ).length,
      terlambat: allDailyRows.filter((r) => r.status_kehadiran === 'Terlambat').length,
      izin_cuti_dinas: allDailyRows.filter((r) =>
        ['Izin', 'Sakit', 'Cuti', 'Dinas Luar', 'Libur'].includes(r.status_kehadiran)
      ).length,
      belum_hadir: allDailyRows.filter((r) => r.status_kehadiran === 'Belum Hadir').length,
    };

    const filteredRows = allDailyRows.filter((r) => {
      if (
        searchNama &&
        !r.full_name.toLowerCase().includes(searchNama) &&
        !r.nipd.toLowerCase().includes(searchNama)
      ) {
        return false;
      }
      if (filterJabatan && !r.jabatan.toLowerCase().includes(filterJabatan)) {
        return false;
      }
      if (filterStatus && r.status_kehadiran !== filterStatus) {
        return false;
      }
      return true;
    });

    if (formatOut === 'csv') {
      const header = [
        'Tanggal',
        'NIPD',
        'Nama Perangkat',
        'Jabatan',
        'Status Kehadiran',
        'Waktu Masuk',
        'Waktu Pulang',
        'Metode',
        'Keterlambatan (Menit)',
        'Keterangan',
      ];
      const csvLines = [
        header.join(','),
        ...filteredRows.map((r) =>
          [
            r.tanggal,
            r.nipd,
            r.full_name,
            r.jabatan,
            r.status_kehadiran,
            r.waktu_masuk || '-',
            r.waktu_pulang || '-',
            r.metode,
            r.terlambat_menit,
            r.keterangan,
          ]
            .map(escapeCsvCell)
            .join(',')
        ),
      ];
      const csvBody = csvLines.join('\r\n');
      const { setCorsHeaders } = require('./utils');
      setCorsHeaders(res);
      res.writeHead(200, {
        'Content-Type': 'text/csv; charset=utf-8',
        'Content-Disposition': `attachment; filename="Rekap-Harian-Absensi-${tanggal}.csv"`,
      });
      res.end(csvBody);
      return;
    }

    return sendJson(res, 200, {
      success: true,
      data: {
        mode: 'harian',
        tanggal,
        summary,
        rows: filteredRows,
      },
    });
  }

  // Admin: Manage daily attendance status (Izin, Sakit, Cuti, Dinas Luar, Libur, Hadir, Belum Hadir)
  if (method === 'PUT' && pathname === '/api/admin/absensi/status-harian') {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    const { fields } = await parseRequestBody(req);
    const userId = Number(fields.user_id);
    const tanggal = String(fields.tanggal || todayLocalYmd()).trim();
    const status = String(fields.status || '').trim();
    const keterangan = String(fields.keterangan || '').trim();

    if (!Number.isInteger(userId) || userId <= 0) {
      return sendError(res, 400, 'ID perangkat desa tidak valid.');
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(tanggal)) {
      return sendError(res, 400, 'Format tanggal harus YYYY-MM-DD.');
    }
    if (!VALID_KEHADIRAN_STATUS.includes(status)) {
      return sendError(
        res,
        400,
        `Status kehadiran harus salah satu dari: ${VALID_KEHADIRAN_STATUS.join(', ')}.`
      );
    }

    const targetUser = db.prepare('SELECT id, full_name FROM users WHERE id = ?').get(userId);
    if (!targetUser) {
      return sendError(res, 404, 'Data perangkat desa tidak ditemukan.');
    }

    const waktuStr = nowLocalIso();
    db.prepare(`
      INSERT INTO absensi_status_harian (user_id, tanggal, status, keterangan, updated_by, updated_at)
      VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(user_id, tanggal) DO UPDATE SET
        status = excluded.status,
        keterangan = excluded.keterangan,
        updated_by = excluded.updated_by,
        updated_at = excluded.updated_at
    `).run(userId, tanggal, status, keterangan, admin.sub, waktuStr);

    return sendJson(res, 200, {
      success: true,
      message: `Status kehadiran ${targetUser.full_name} pada ${tanggal} diperbarui menjadi ${status}.`,
      data: { user_id: userId, tanggal, status, keterangan },
    });
  }

  // ==================== LEGACY GPS + SELFIE ABSENSI (PRESERVED) ====================
  if (method === 'POST' && pathname === '/api/absensi/verify-location') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const { fields } = await parseRequestBody(req);
    const lat = Number(fields.latitude);
    const lng = Number(fields.longitude);

    if (
      !Number.isFinite(lat) ||
      !Number.isFinite(lng) ||
      lat < -90 ||
      lat > 90 ||
      lng < -180 ||
      lng > 180
    ) {
      return sendError(res, 400, 'Koordinat latitude/longitude tidak valid.');
    }

    const jarakMeter = haversineMeters(
      lat,
      lng,
      config.office.lat,
      config.office.lng
    );
    const lokasiValid = jarakMeter <= config.office.radiusMeters;

    return sendJson(res, 200, {
      success: true,
      data: {
        lokasi_valid: lokasiValid,
        jarak_meter: jarakMeter,
        radius_meter: config.office.radiusMeters,
        kantor: config.office,
        pesan: lokasiValid
          ? `Lokasi Terverifikasi! Anda berada di area ${config.office.name} (Jarak ${jarakMeter} meter, Radius maks ${config.office.radiusMeters} meter).`
          : `Di luar radius kantor desa. Jarak Anda ${jarakMeter} meter dari ${config.office.name} (maks ${config.office.radiusMeters} meter).`,
      },
    });
  }

  if (method === 'POST' && pathname === '/api/absensi') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const { fields, files } = await parseRequestBody(req);
    const jenis = String(fields.jenis || '').trim().toUpperCase();
    const lat = Number(fields.latitude);
    const lng = Number(fields.longitude);
    const catatan = fields.catatan ? String(fields.catatan).trim() : null;

    if (!['MASUK', 'PULANG'].includes(jenis)) {
      return sendError(res, 400, 'Jenis absensi harus MASUK atau PULANG.');
    }
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) {
      return sendError(
        res,
        400,
        'Koordinat GPS (latitude & longitude) wajib dikirim.'
      );
    }

    const jarakMeter = haversineMeters(
      lat,
      lng,
      config.office.lat,
      config.office.lng
    );
    const lokasiValid = jarakMeter <= config.office.radiusMeters ? 1 : 0;

    if (!lokasiValid) {
      return sendError(
        res,
        400,
        `Absensi ditolak: lokasi berada ${jarakMeter}m dari ${config.office.name} (maks ${config.office.radiusMeters}m).`,
        { jarak_meter: jarakMeter, radius_meter: config.office.radiusMeters }
      );
    }

    const fotoUrl = parseFotoFromRequest(fields, files, 'absensi');
    if (!fotoUrl) {
      return sendError(
        res,
        400,
        'Foto selfie bukti kehadiran wajib dilampirkan.'
      );
    }

    const now = new Date();
    const tanggal = todayLocalYmd(now);
    const waktuServer = nowLocalIso(now);
    const terlambatMenit =
      jenis === 'MASUK' ? computeLatenessMinutes('08:00', now) : 0;
    const statusKehadiran = terlambatMenit > 0 ? 'Terlambat' : 'Hadir';

    const info = db
      .prepare(`
        INSERT INTO absensi (
          user_id, jenis, latitude, longitude, jarak_meter, lokasi_valid,
          foto_url, catatan, metode, tanggal, status_kehadiran, terlambat_menit, waktu_absen
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'GPS', ?, ?, ?, ?)
      `)
      .run(
        authUser.sub,
        jenis,
        lat,
        lng,
        jarakMeter,
        lokasiValid,
        fotoUrl,
        catatan,
        tanggal,
        statusKehadiran,
        terlambatMenit,
        waktuServer
      );

    if (jenis === 'MASUK') {
      db.prepare(`
        INSERT INTO absensi_status_harian (user_id, tanggal, status, keterangan, updated_by, updated_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, tanggal) DO UPDATE SET
          status = excluded.status,
          updated_at = excluded.updated_at
      `).run(
        authUser.sub,
        tanggal,
        statusKehadiran,
        'Presensi GPS + Swafoto',
        authUser.sub,
        waktuServer
      );
    }

    const created = db
      .prepare(`
        SELECT a.*, u.full_name, u.jabatan, u.username
        FROM absensi a
        JOIN users u ON u.id = a.user_id
        WHERE a.id = ?
      `)
      .get(info.lastInsertRowid);

    return sendJson(res, 201, {
      success: true,
      message: `Absensi ${jenis} berhasil dicatat.`,
      data: created,
    });
  }

  if (method === 'GET' && pathname === '/api/absensi') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const rows =
      authUser.role === 'admin'
        ? db
            .prepare(`
              SELECT a.*, u.full_name, u.jabatan, u.username, u.nipd
              FROM absensi a
              JOIN users u ON u.id = a.user_id
              ORDER BY a.id DESC
              LIMIT 100
            `)
            .all()
        : db
            .prepare(`
              SELECT a.*, u.full_name, u.jabatan, u.username, u.nipd
              FROM absensi a
              JOIN users u ON u.id = a.user_id
              WHERE a.user_id = ?
              ORDER BY a.id DESC
              LIMIT 50
            `)
            .all(authUser.sub);

    return sendJson(res, 200, { success: true, data: rows });
  }

  // ==================== ADMIN / PERANGKAT MANAGEMENT ====================
  if (method === 'GET' && pathname === '/api/admin/dashboard') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const nowSec = Math.floor(Date.now() / 1000);
    syncExpiredQrSessions(db, nowSec);
    const activeQr = db
      .prepare('SELECT id FROM qr_absensi_sessions WHERE is_active = 1 LIMIT 1')
      .get();

    const summary = {
      total_surat: db.prepare('SELECT COUNT(*) AS c FROM pengajuan_surat').get().c,
      surat_proses: db
        .prepare(
          "SELECT COUNT(*) AS c FROM pengajuan_surat WHERE status IN ('Menunggu', 'Proses')"
        )
        .get().c,
      surat_siap: db
        .prepare("SELECT COUNT(*) AS c FROM pengajuan_surat WHERE status = 'Siap'")
        .get().c,
      total_pengaduan: db.prepare('SELECT COUNT(*) AS c FROM pengaduan').get().c,
      pengaduan_aktif: db
        .prepare(
          "SELECT COUNT(*) AS c FROM pengaduan WHERE status IN ('Menunggu', 'Diproses', 'Ditindaklanjuti')"
        )
        .get().c,
      total_berita: db.prepare('SELECT COUNT(*) AS c FROM berita').get().c,
      total_agenda: db.prepare('SELECT COUNT(*) AS c FROM agenda').get().c,
      total_absensi: db.prepare('SELECT COUNT(*) AS c FROM absensi').get().c,
      total_pemerintahan: db.prepare('SELECT COUNT(*) AS c FROM pemerintahan').get().c,
      total_lembaga: db.prepare('SELECT COUNT(*) AS c FROM lembaga').get().c,
      total_umkm: db.prepare('SELECT COUNT(*) AS c FROM umkm').get().c,
      total_galeri: db.prepare('SELECT COUNT(*) AS c FROM galeri_foto').get().c,
      total_qr_perangkat: db.prepare('SELECT COUNT(*) AS c FROM perangkat_qr_codes WHERE is_active = 1').get().c,
      qr_session_active: Boolean(activeQr),
    };
    return sendJson(res, 200, { success: true, data: summary });
  }

  // Surat status update & delete (appends audit trail to riwayat_json)
  const adminSuratStatusMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)\/status$/);
  if (method === 'PATCH' && adminSuratStatusMatch) {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const id = Number(adminSuratStatusMatch[1]);
    const existing = db
      .prepare('SELECT * FROM pengajuan_surat WHERE id = ?')
      .get(id);
    if (!existing) return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');

    const { fields } = await parseRequestBody(req);
    const status = String(fields.status || '').trim();
    const catatan =
      fields.catatan_admin !== undefined
        ? String(fields.catatan_admin)
        : existing.catatan_admin;
    if (!VALID_SURAT_STATUS.includes(status)) {
      return sendError(
        res,
        400,
        `Status tidak valid. Pilih salah satu: ${VALID_SURAT_STATUS.join(', ')}.`
      );
    }

    const waktuStr = nowLocalIso();
    const history = parseHistoryJson(existing.riwayat_json);
    history.push({
      status,
      waktu: waktuStr,
      keterangan: catatan
        ? `Status diperbarui: ${catatan}`
        : `Status permohonan diubah menjadi ${status}.`,
    });

    db.prepare(`
      UPDATE pengajuan_surat
      SET status = ?, catatan_admin = ?, riwayat_json = ?, updated_at = ?
      WHERE id = ?
    `).run(status, catatan, JSON.stringify(history), waktuStr, id);

    const updated = db
      .prepare('SELECT * FROM pengajuan_surat WHERE id = ?')
      .get(id);
    return sendJson(res, 200, {
      success: true,
      message: 'Status surat diperbarui.',
      data: { ...updated, riwayat: history },
    });
  }

  const adminSuratDeleteMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)$/);
  if (method === 'DELETE' && adminSuratDeleteMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const resDel = db
      .prepare('DELETE FROM pengajuan_surat WHERE id = ?')
      .run(Number(adminSuratDeleteMatch[1]));
    if (resDel.changes === 0) {
      return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');
    }
    return sendJson(res, 200, { success: true, message: 'Pengajuan surat dihapus.' });
  }

  // Pengaduan status update & delete (appends audit trail to riwayat_json)
  const adminPengaduanStatusMatch = pathname.match(
    /^\/api\/admin\/pengaduan\/(\d+)\/status$/
  );
  if (method === 'PATCH' && adminPengaduanStatusMatch) {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const id = Number(adminPengaduanStatusMatch[1]);
    const existing = db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(id);
    if (!existing) return sendError(res, 404, 'Pengaduan tidak ditemukan.');

    const { fields } = await parseRequestBody(req);
    const status = String(fields.status || '').trim();
    const tanggapan =
      fields.tanggapan_admin !== undefined
        ? String(fields.tanggapan_admin)
        : existing.tanggapan_admin;
    if (!VALID_PENGADUAN_STATUS.includes(status)) {
      return sendError(
        res,
        400,
        `Status tidak valid. Pilih salah satu: ${VALID_PENGADUAN_STATUS.join(', ')}.`
      );
    }

    const waktuStr = nowLocalIso();
    const history = parseHistoryJson(existing.riwayat_json);
    history.push({
      status,
      waktu: waktuStr,
      keterangan: tanggapan
        ? `Tindak lanjut desa: ${tanggapan}`
        : `Status laporan diubah menjadi ${status}.`,
    });

    db.prepare(`
      UPDATE pengaduan
      SET status = ?, tanggapan_admin = ?, riwayat_json = ?, updated_at = ?
      WHERE id = ?
    `).run(status, tanggapan, JSON.stringify(history), waktuStr, id);

    const updated = db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(id);
    return sendJson(res, 200, {
      success: true,
      message: 'Status pengaduan diperbarui.',
      data: { ...updated, riwayat: history },
    });
  }

  const adminPengaduanDeleteMatch = pathname.match(/^\/api\/admin\/pengaduan\/(\d+)$/);
  if (method === 'DELETE' && adminPengaduanDeleteMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const id = Number(adminPengaduanDeleteMatch[1]);
    const existing = db
      .prepare('SELECT foto_url FROM pengaduan WHERE id = ?')
      .get(id);
    if (!existing) return sendError(res, 404, 'Pengaduan tidak ditemukan.');
    db.prepare('DELETE FROM pengaduan WHERE id = ?').run(id);
    deleteUploadedFile(existing.foto_url);
    return sendJson(res, 200, { success: true, message: 'Pengaduan dihapus.' });
  }

  // Berita CRUD
  if (method === 'POST' && pathname === '/api/admin/berita') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const { fields, files } = await parseRequestBody(req);
    const judul = String(fields.judul || '').trim();
    const isiLengkap = String(fields.isi_lengkap || '').trim();
    const tanggal = String(fields.tanggal || formatIndonesianDate()).trim();
    const snippet = String(
      fields.snippet ||
        (isiLengkap.length > 100 ? `${isiLengkap.slice(0, 100)}...` : isiLengkap)
    ).trim();
    if (!judul || !isiLengkap) {
      return sendError(res, 400, 'Judul dan isi berita wajib diisi.');
    }
    const uploadedGambar = parseFotoFromRequest(fields, files, 'berita');
    const gambarUrl =
      uploadedGambar ||
      (fields.gambar_url ? String(fields.gambar_url).trim() : null);
    const info = db
      .prepare(`
        INSERT INTO berita (judul, tanggal, snippet, isi_lengkap, gambar_url, is_published)
        VALUES (?, ?, ?, ?, ?, ?)
      `)
      .run(
        judul,
        tanggal,
        snippet,
        isiLengkap,
        gambarUrl,
        fields.is_published === false ? 0 : 1
      );
    const created = db
      .prepare('SELECT * FROM berita WHERE id = ?')
      .get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Berita berhasil ditambahkan.',
      data: created,
    });
  }

  const adminBeritaMatch = pathname.match(/^\/api\/admin\/berita\/(\d+)$/);
  if (adminBeritaMatch) {
    const id = Number(adminBeritaMatch[1]);
    if (method === 'PUT') {
      const authUser = requireAuth(req, res);
      if (!authUser) return;
      const existing = db.prepare('SELECT * FROM berita WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Berita tidak ditemukan.');
      const { fields, files } = await parseRequestBody(req);
      let gambarUrl = existing.gambar_url;
      const uploadedGambar = parseFotoFromRequest(fields, files, 'berita');
      if (uploadedGambar) {
        deleteUploadedFile(existing.gambar_url);
        gambarUrl = uploadedGambar;
      } else if (fields.remove_foto === true || fields.remove_foto === '1') {
        deleteUploadedFile(existing.gambar_url);
        gambarUrl = null;
      } else if (fields.gambar_url !== undefined) {
        gambarUrl = fields.gambar_url ? String(fields.gambar_url).trim() : null;
      }

      db.prepare(`
        UPDATE berita
        SET judul = ?, tanggal = ?, snippet = ?, isi_lengkap = ?, gambar_url = ?, is_published = ?,
            updated_at = datetime('now', 'localtime')
        WHERE id = ?
      `).run(
        fields.judul !== undefined ? String(fields.judul).trim() : existing.judul,
        fields.tanggal !== undefined ? String(fields.tanggal).trim() : existing.tanggal,
        fields.snippet !== undefined ? String(fields.snippet).trim() : existing.snippet,
        fields.isi_lengkap !== undefined
          ? String(fields.isi_lengkap).trim()
          : existing.isi_lengkap,
        gambarUrl,
        fields.is_published !== undefined
          ? fields.is_published
            ? 1
            : 0
          : existing.is_published,
        id
      );
      const updated = db.prepare('SELECT * FROM berita WHERE id = ?').get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Berita diperbarui.',
        data: updated,
      });
    }
    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const existing = db
        .prepare('SELECT gambar_url FROM berita WHERE id = ?')
        .get(id);
      if (!existing) return sendError(res, 404, 'Berita tidak ditemukan.');
      db.prepare('DELETE FROM berita WHERE id = ?').run(id);
      deleteUploadedFile(existing.gambar_url);
      return sendJson(res, 200, { success: true, message: 'Berita dihapus.' });
    }
  }

  // Agenda CRUD
  if (method === 'POST' && pathname === '/api/admin/agenda') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const { fields } = await parseRequestBody(req);
    const judul = String(fields.judul || '').trim();
    const waktuLabel = String(fields.waktu_label || '').trim();
    if (!judul || !waktuLabel) {
      return sendError(res, 400, 'Judul dan waktu agenda wajib diisi.');
    }
    const info = db
      .prepare(
        'INSERT INTO agenda (judul, waktu_label, lokasi, deskripsi) VALUES (?, ?, ?, ?)'
      )
      .run(judul, waktuLabel, fields.lokasi || null, fields.deskripsi || null);
    const created = db
      .prepare('SELECT * FROM agenda WHERE id = ?')
      .get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Agenda ditambahkan.',
      data: created,
    });
  }

  const adminAgendaMatch = pathname.match(/^\/api\/admin\/agenda\/(\d+)$/);
  if (adminAgendaMatch) {
    const id = Number(adminAgendaMatch[1]);
    if (method === 'PUT') {
      const authUser = requireAuth(req, res);
      if (!authUser) return;
      const existing = db.prepare('SELECT * FROM agenda WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Agenda tidak ditemukan.');
      const { fields } = await parseRequestBody(req);
      db.prepare(
        'UPDATE agenda SET judul = ?, waktu_label = ?, lokasi = ?, deskripsi = ? WHERE id = ?'
      ).run(
        fields.judul !== undefined ? String(fields.judul).trim() : existing.judul,
        fields.waktu_label !== undefined
          ? String(fields.waktu_label).trim()
          : existing.waktu_label,
        fields.lokasi !== undefined ? fields.lokasi : existing.lokasi,
        fields.deskripsi !== undefined ? fields.deskripsi : existing.deskripsi,
        id
      );
      const updated = db.prepare('SELECT * FROM agenda WHERE id = ?').get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Agenda diperbarui.',
        data: updated,
      });
    }
    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const resDel = db.prepare('DELETE FROM agenda WHERE id = ?').run(id);
      if (resDel.changes === 0) {
        return sendError(res, 404, 'Agenda tidak ditemukan.');
      }
      return sendJson(res, 200, { success: true, message: 'Agenda dihapus.' });
    }
  }

  // Profil Desa update (admin)
  if (method === 'PUT' && pathname === '/api/admin/profil') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const existing = db.prepare('SELECT * FROM profil_desa WHERE id = 1').get();
    const { fields } = await parseRequestBody(req);
    const statistikJson = Array.isArray(fields.statistik)
      ? JSON.stringify(fields.statistik)
      : existing.statistik_json;
    db.prepare(`
      UPDATE profil_desa
      SET sejarah = ?, visi = ?, misi = ?, email = ?, telepon = ?, alamat = ?,
          statistik_json = ?, updated_at = datetime('now', 'localtime')
      WHERE id = 1
    `).run(
      fields.sejarah !== undefined ? String(fields.sejarah) : existing.sejarah,
      fields.visi !== undefined ? String(fields.visi) : existing.visi,
      fields.misi !== undefined ? String(fields.misi) : existing.misi,
      fields.email !== undefined ? String(fields.email) : existing.email,
      fields.telepon !== undefined ? String(fields.telepon) : existing.telepon,
      fields.alamat !== undefined ? String(fields.alamat) : existing.alamat,
      statistikJson
    );
    const updated = db.prepare('SELECT * FROM profil_desa WHERE id = 1').get();
    return sendJson(res, 200, {
      success: true,
      message: 'Profil desa diperbarui.',
      data: formatProfilRow(updated),
    });
  }

  // ==================== STRUKTUR PEMERINTAHAN FULL CRUD (ADMIN ONLY) ====================
  if (method === 'POST' && pathname === '/api/admin/pemerintahan') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const { fields, files } = await parseRequestBody(req);
    const nama = String(fields.nama || '').trim();
    const jabatan = String(fields.jabatan || '').trim();
    const level = VALID_PEM_LEVEL.includes(fields.level) ? fields.level : 'sub';
    const urutan = Number.isFinite(Number(fields.urutan)) ? Number(fields.urutan) : 0;
    const deskripsi = String(fields.deskripsi || '').trim();
    const kontak = String(fields.kontak || '').trim();
    const aktif =
      fields.aktif === false || fields.aktif === 0 || fields.aktif === '0' ? 0 : 1;

    if (!nama || !jabatan) {
      return sendError(res, 400, 'Nama lengkap dan jabatan perangkat desa wajib diisi.');
    }

    const fotoUrl = parseFotoFromRequest(fields, files, 'perangkat');
    const waktuStr = nowLocalIso();

    const info = db
      .prepare(`
        INSERT INTO pemerintahan (
          nama, jabatan, level, urutan, foto_url, deskripsi, kontak, aktif, created_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `)
      .run(
        nama,
        jabatan,
        level,
        urutan,
        fotoUrl,
        deskripsi,
        kontak,
        aktif,
        waktuStr,
        waktuStr
      );

    const created = db
      .prepare('SELECT * FROM pemerintahan WHERE id = ?')
      .get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Data perangkat desa berhasil ditambahkan.',
      data: created,
    });
  }

  const adminPemMatch = pathname.match(/^\/api\/admin\/pemerintahan\/(\d+)$/);
  if (adminPemMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const id = Number(adminPemMatch[1]);

    if (method === 'PUT' || method === 'PATCH') {
      const existing = db
        .prepare('SELECT * FROM pemerintahan WHERE id = ?')
        .get(id);
      if (!existing) {
        return sendError(res, 404, 'Data perangkat desa tidak ditemukan.');
      }

      const { fields, files } = await parseRequestBody(req);
      let nextFotoUrl = existing.foto_url;
      const uploadedFoto = parseFotoFromRequest(fields, files, 'perangkat');
      if (uploadedFoto) {
        deleteUploadedFile(existing.foto_url);
        nextFotoUrl = uploadedFoto;
      } else if (fields.remove_foto === true || fields.remove_foto === '1') {
        deleteUploadedFile(existing.foto_url);
        nextFotoUrl = null;
      }

      const nextNama =
        fields.nama !== undefined ? String(fields.nama).trim() : existing.nama;
      const nextJabatan =
        fields.jabatan !== undefined
          ? String(fields.jabatan).trim()
          : existing.jabatan;
      if (!nextNama || !nextJabatan) {
        return sendError(res, 400, 'Nama lengkap dan jabatan tidak boleh kosong.');
      }

      const nextLevel = VALID_PEM_LEVEL.includes(fields.level)
        ? fields.level
        : existing.level;
      const nextUrutan =
        fields.urutan !== undefined && Number.isFinite(Number(fields.urutan))
          ? Number(fields.urutan)
          : existing.urutan;
      const nextDeskripsi =
        fields.deskripsi !== undefined
          ? String(fields.deskripsi).trim()
          : existing.deskripsi || '';
      const nextKontak =
        fields.kontak !== undefined
          ? String(fields.kontak).trim()
          : existing.kontak || '';
      const nextAktif =
        fields.aktif !== undefined
          ? fields.aktif === false || fields.aktif === 0 || fields.aktif === '0'
            ? 0
            : 1
          : existing.aktif;

      db.prepare(`
        UPDATE pemerintahan
        SET nama = ?, jabatan = ?, level = ?, urutan = ?, foto_url = ?,
            deskripsi = ?, kontak = ?, aktif = ?, updated_at = ?
        WHERE id = ?
      `).run(
        nextNama,
        nextJabatan,
        nextLevel,
        nextUrutan,
        nextFotoUrl,
        nextDeskripsi,
        nextKontak,
        nextAktif,
        nowLocalIso(),
        id
      );

      const updated = db
        .prepare('SELECT * FROM pemerintahan WHERE id = ?')
        .get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Data perangkat desa diperbarui.',
        data: updated,
      });
    }

    if (method === 'DELETE') {
      const existing = db
        .prepare('SELECT foto_url FROM pemerintahan WHERE id = ?')
        .get(id);
      if (!existing) return sendError(res, 404, 'Data tidak ditemukan.');
      db.prepare('DELETE FROM pemerintahan WHERE id = ?').run(id);
      deleteUploadedFile(existing.foto_url);
      return sendJson(res, 200, {
        success: true,
        message: 'Data perangkat desa dihapus.',
      });
    }
  }

  // Lembaga CRUD (admin)
  if (method === 'POST' && pathname === '/api/admin/lembaga') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const { fields } = await parseRequestBody(req);
    const nama = String(fields.nama || '').trim();
    const pimpinan = String(fields.pimpinan || '').trim();
    const deskripsi = String(fields.deskripsi || '').trim();
    if (!nama || !pimpinan || !deskripsi) {
      return sendError(
        res,
        400,
        'Nama, pimpinan, dan deskripsi lembaga wajib diisi.'
      );
    }
    const pengurusJson = Array.isArray(fields.pengurus)
      ? JSON.stringify(fields.pengurus)
      : '[]';
    const info = db
      .prepare(
        'INSERT INTO lembaga (nama, pimpinan, deskripsi, pengurus_json, urutan) VALUES (?, ?, ?, ?, ?)'
      )
      .run(nama, pimpinan, deskripsi, pengurusJson, Number(fields.urutan || 0));
    const created = db
      .prepare('SELECT * FROM lembaga WHERE id = ?')
      .get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Lembaga ditambahkan.',
      data: formatLembagaRow(created),
    });
  }

  const adminLembagaMatch = pathname.match(/^\/api\/admin\/lembaga\/(\d+)$/);
  if (adminLembagaMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const id = Number(adminLembagaMatch[1]);
    if (method === 'PUT') {
      const existing = db.prepare('SELECT * FROM lembaga WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Lembaga tidak ditemukan.');
      const { fields } = await parseRequestBody(req);
      const pengurusJson = Array.isArray(fields.pengurus)
        ? JSON.stringify(fields.pengurus)
        : existing.pengurus_json;
      db.prepare(
        'UPDATE lembaga SET nama = ?, pimpinan = ?, deskripsi = ?, pengurus_json = ?, urutan = ? WHERE id = ?'
      ).run(
        fields.nama !== undefined ? String(fields.nama).trim() : existing.nama,
        fields.pimpinan !== undefined
          ? String(fields.pimpinan).trim()
          : existing.pimpinan,
        fields.deskripsi !== undefined
          ? String(fields.deskripsi).trim()
          : existing.deskripsi,
        pengurusJson,
        fields.urutan !== undefined ? Number(fields.urutan) : existing.urutan,
        id
      );
      const updated = db.prepare('SELECT * FROM lembaga WHERE id = ?').get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Lembaga diperbarui.',
        data: formatLembagaRow(updated),
      });
    }
    if (method === 'DELETE') {
      const resDel = db.prepare('DELETE FROM lembaga WHERE id = ?').run(id);
      if (resDel.changes === 0) {
        return sendError(res, 404, 'Lembaga tidak ditemukan.');
      }
      return sendJson(res, 200, { success: true, message: 'Lembaga dihapus.' });
    }
  }

  // ==================== KATALOG UMKM FULL CRUD (ADMIN / PERANGKAT) ====================
  if (method === 'POST' && pathname === '/api/admin/umkm') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const { fields, files } = await parseRequestBody(req);
    const nama = String(fields.nama || '').trim();
    const kategori = String(fields.kategori || '').trim();
    const pelakuUsaha = String(fields.pelaku_usaha || '').trim();
    const lokasi = String(fields.lokasi || 'Desa Cibinuang').trim();
    const deskripsi = String(fields.deskripsi || '').trim();
    const infoUnggulan = String(fields.info_unggulan || '').trim();
    const kontakWa = String(fields.kontak_wa || '').trim();
    const urutan = Number.isFinite(Number(fields.urutan)) ? Number(fields.urutan) : 0;
    const aktif =
      fields.aktif === false || fields.aktif === 0 || fields.aktif === '0' ? 0 : 1;

    if (!nama || !kategori || !pelakuUsaha || !deskripsi) {
      return sendError(
        res,
        400,
        'Nama produk, kategori, pelaku usaha, dan deskripsi UMKM wajib diisi.'
      );
    }

    const uploadedFoto = parseFotoFromRequest(fields, files, 'umkm');
    const fotoUrl =
      uploadedFoto ||
      (fields.foto_url && String(fields.foto_url).trim()
        ? String(fields.foto_url).trim()
        : null);
    const waktuStr = nowLocalIso();

    const info = db
      .prepare(`
        INSERT INTO umkm (
          nama, kategori, pelaku_usaha, lokasi, deskripsi, info_unggulan,
          kontak_wa, foto_url, urutan, aktif, created_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `)
      .run(
        nama,
        kategori,
        pelakuUsaha,
        lokasi,
        deskripsi,
        infoUnggulan,
        kontakWa,
        fotoUrl,
        urutan,
        aktif,
        waktuStr,
        waktuStr
      );

    const created = db.prepare('SELECT * FROM umkm WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Produk UMKM berhasil ditambahkan.',
      data: created,
    });
  }

  const adminUmkmMatch = pathname.match(/^\/api\/admin\/umkm\/(\d+)$/);
  if (adminUmkmMatch) {
    const id = Number(adminUmkmMatch[1]);
    if (method === 'PUT' || method === 'PATCH') {
      const authUser = requireAuth(req, res);
      if (!authUser) return;
      const existing = db.prepare('SELECT * FROM umkm WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Data UMKM tidak ditemukan.');

      const { fields, files } = await parseRequestBody(req);
      let nextFoto = existing.foto_url;
      const uploadedFoto = parseFotoFromRequest(fields, files, 'umkm');
      if (uploadedFoto) {
        deleteUploadedFile(existing.foto_url);
        nextFoto = uploadedFoto;
      } else if (fields.foto_url !== undefined) {
        nextFoto = String(fields.foto_url).trim() || null;
      }

      const nextNama = fields.nama !== undefined ? String(fields.nama).trim() : existing.nama;
      const nextKategori =
        fields.kategori !== undefined ? String(fields.kategori).trim() : existing.kategori;
      const nextPelaku =
        fields.pelaku_usaha !== undefined
          ? String(fields.pelaku_usaha).trim()
          : existing.pelaku_usaha;
      const nextDeskripsi =
        fields.deskripsi !== undefined
          ? String(fields.deskripsi).trim()
          : existing.deskripsi;
      if (!nextNama || !nextKategori || !nextPelaku || !nextDeskripsi) {
        return sendError(res, 400, 'Field wajib UMKM tidak boleh kosong.');
      }

      db.prepare(`
        UPDATE umkm
        SET nama = ?, kategori = ?, pelaku_usaha = ?, lokasi = ?, deskripsi = ?,
            info_unggulan = ?, kontak_wa = ?, foto_url = ?, urutan = ?, aktif = ?, updated_at = ?
        WHERE id = ?
      `).run(
        nextNama,
        nextKategori,
        nextPelaku,
        fields.lokasi !== undefined ? String(fields.lokasi).trim() : existing.lokasi,
        nextDeskripsi,
        fields.info_unggulan !== undefined
            ? String(fields.info_unggulan).trim()
            : existing.info_unggulan,
        fields.kontak_wa !== undefined ? String(fields.kontak_wa).trim() : existing.kontak_wa,
        nextFoto,
        fields.urutan !== undefined ? Number(fields.urutan) : existing.urutan,
        fields.aktif !== undefined
            ? fields.aktif === false || fields.aktif === 0 || fields.aktif === '0'
              ? 0
              : 1
            : existing.aktif,
        nowLocalIso(),
        id
      );

      const updated = db.prepare('SELECT * FROM umkm WHERE id = ?').get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Data UMKM diperbarui.',
        data: updated,
      });
    }

    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const existing = db.prepare('SELECT foto_url FROM umkm WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Data UMKM tidak ditemukan.');
      db.prepare('DELETE FROM umkm WHERE id = ?').run(id);
      deleteUploadedFile(existing.foto_url);
      return sendJson(res, 200, { success: true, message: 'Data UMKM dihapus.' });
    }
  }

  // ==================== DATABASE BACKUP & SNAPSHOT (ADMIN ONLY) ====================
  if (method === 'GET' && pathname === '/api/admin/backups') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    return sendJson(res, 200, {
      success: true,
      data: {
        backups: listDatabaseBackups(),
        db_engine: 'SQLite 3 (WAL Mode)',
      },
    });
  }

  if (method === 'POST' && pathname === '/api/admin/backups') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const snap = createDatabaseBackup('admin_snapshot');
    return sendJson(res, 201, {
      success: true,
      message: `Snapshot cadangan database berhasil dibuat (${snap.filename}).`,
      data: {
        filename: snap.filename,
        size_bytes: snap.sizeBytes,
        created_at: snap.createdAt,
      },
    });
  }

  const downloadBackupMatch = pathname.match(/^\/api\/admin\/backups\/([^/]+)$/);
  if (method === 'GET' && downloadBackupMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const fs = require('node:fs');
    const path = require('node:path');
    const rawName = decodeURIComponent(downloadBackupMatch[1]);
    const safeBase = path.basename(rawName);
    if (safeBase !== rawName || (!safeBase.endsWith('.db') && !safeBase.endsWith('.json'))) {
      return sendError(res, 400, 'Nama file backup tidak valid.');
    }
    const target = path.resolve(config.backupDir, safeBase);
    const root = path.resolve(config.backupDir);
    if (!target.startsWith(root + path.sep) || !fs.existsSync(target)) {
      return sendError(res, 404, 'File backup tidak ditemukan.');
    }
    const stat = fs.statSync(target);
    setCorsHeaders(res);
    res.writeHead(200, {
      'Content-Type': 'application/octet-stream',
      'Content-Disposition': `attachment; filename="${safeBase}"`,
      'Content-Length': stat.size,
      'X-Content-Type-Options': 'nosniff',
    });
    fs.createReadStream(target).pipe(res);
    return;
  }

  // ==================== GALERI FOTO / MANAJEMEN FOTO DESA (ADMIN ONLY) ====================
  if (method === 'POST' && pathname === '/api/admin/galeri') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const { fields, files } = await parseRequestBody(req);
    const judul = String(fields.judul || '').trim();
    const deskripsi = String(fields.deskripsi || '').trim();
    const kategori = String(fields.kategori || 'Kegiatan desa').trim();
    const penempatan = String(fields.penempatan || 'galeri').trim();
    const urutan = Number.isFinite(Number(fields.urutan)) ? Number(fields.urutan) : 0;
    const isFeatured =
      fields.is_featured === true || fields.is_featured === 1 || fields.is_featured === '1'
        ? 1
        : 0;
    const aktif =
      fields.aktif === false || fields.aktif === 0 || fields.aktif === '0' ? 0 : 1;

    if (!judul) {
      return sendError(res, 400, 'Judul foto wajib diisi.');
    }

    const uploadedFoto = parseFotoFromRequest(fields, files, 'galeri');
    const fotoUrl =
      uploadedFoto ||
      (fields.foto_url && String(fields.foto_url).trim()
        ? String(fields.foto_url).trim()
        : null);
    if (!fotoUrl) {
      return sendError(res, 400, 'File foto wajib diunggah atau diisi URL gambarnya.');
    }

    const waktuStr = nowLocalIso();
    const info = db
      .prepare(`
        INSERT INTO galeri_foto (
          judul, deskripsi, kategori, penempatan, foto_url, storage_path,
          urutan, is_featured, aktif, created_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      `)
      .run(
        judul,
        deskripsi,
        kategori,
        penempatan,
        fotoUrl,
        uploadedFoto || null,
        urutan,
        isFeatured,
        aktif,
        waktuStr,
        waktuStr
      );

    const created = db
      .prepare('SELECT * FROM galeri_foto WHERE id = ?')
      .get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: 'Foto berhasil ditambahkan ke Galeri Desa.',
      data: created,
    });
  }

  const adminGaleriMatch = pathname.match(/^\/api\/admin\/galeri\/(\d+)$/);
  if (adminGaleriMatch) {
    const id = Number(adminGaleriMatch[1]);
    if (method === 'PUT' || method === 'PATCH') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const existing = db.prepare('SELECT * FROM galeri_foto WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Foto tidak ditemukan.');

      const { fields, files } = await parseRequestBody(req);
      let nextFoto = existing.foto_url;
      let nextStorage = existing.storage_path;
      const uploaded = parseFotoFromRequest(fields, files, 'galeri');
      if (uploaded) {
        deleteUploadedFile(existing.storage_path || existing.foto_url);
        nextFoto = uploaded;
        nextStorage = uploaded;
      } else if (fields.foto_url !== undefined && String(fields.foto_url).trim()) {
        nextFoto = String(fields.foto_url).trim();
      }

      const nextJudul =
        fields.judul !== undefined ? String(fields.judul).trim() : existing.judul;
      if (!nextJudul) return sendError(res, 400, 'Judul foto tidak boleh kosong.');

      db.prepare(`
        UPDATE galeri_foto
        SET judul = ?, deskripsi = ?, kategori = ?, penempatan = ?, foto_url = ?,
            storage_path = ?, urutan = ?, is_featured = ?, aktif = ?, updated_at = ?
        WHERE id = ?
      `).run(
        nextJudul,
        fields.deskripsi !== undefined
          ? String(fields.deskripsi).trim()
          : existing.deskripsi,
        fields.kategori !== undefined
          ? String(fields.kategori).trim()
          : existing.kategori,
        fields.penempatan !== undefined
          ? String(fields.penempatan).trim()
          : existing.penempatan,
        nextFoto,
        nextStorage,
        fields.urutan !== undefined ? Number(fields.urutan) : existing.urutan,
        fields.is_featured !== undefined
          ? fields.is_featured === true ||
            fields.is_featured === 1 ||
            fields.is_featured === '1'
            ? 1
            : 0
          : existing.is_featured,
        fields.aktif !== undefined
          ? fields.aktif === false || fields.aktif === 0 || fields.aktif === '0'
            ? 0
            : 1
          : existing.aktif,
        nowLocalIso(),
        id
      );

      const updated = db.prepare('SELECT * FROM galeri_foto WHERE id = ?').get(id);
      return sendJson(res, 200, {
        success: true,
        message: 'Data foto berhasil diperbarui.',
        data: updated,
      });
    }

    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const existing = db.prepare('SELECT * FROM galeri_foto WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Foto tidak ditemukan.');
      db.prepare('DELETE FROM galeri_foto WHERE id = ?').run(id);
      deleteUploadedFile(existing.storage_path || existing.foto_url);
      return sendJson(res, 200, { success: true, message: 'Foto dihapus dari galeri.' });
    }
  }

  // ==================== MANAJEMEN QR PERMANEN PERANGKAT DESA & SESI KERJA 12 JAM ====================

  // Sync helper: ensure every official in `pemerintahan` has a matching `users` login row so unlimited officials can receive permanent QRs
  function syncPemerintahanToUsers() {
    const pemRows = db.prepare('SELECT * FROM pemerintahan ORDER BY urutan ASC, id ASC').all();
    const allUsers = db.prepare('SELECT * FROM users').all();
    for (const p of pemRows) {
      const baseName = String(p.nama || '').split(',')[0].trim().toLowerCase();
      const matched = allUsers.find((u) =>
        String(u.full_name || '').split(',')[0].trim().toLowerCase() === baseName
      );
      if (!matched) {
        const slug =
          baseName.replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '') || 'perangkat';
        const uname = `${slug}_${p.id}`;
        const nipd = `CBN-SOTK-${String(p.id).padStart(3, '0')}`;
        db.prepare(`
          INSERT OR IGNORE INTO users (username, nipd, password_hash, full_name, jabatan, role, aktif)
          VALUES (?, ?, ?, ?, ?, 'perangkat', ?)
        `).run(uname, nipd, hashPassword('123456'), p.nama, p.jabatan, p.aktif);
      }
    }
  }

  function generatePermanentStaffQrToken() {
    const uid = `PRF-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;
    const secret = crypto.randomBytes(20).toString('hex');
    return { qrUid: uid, qrToken: `CBNSTF.${uid}.${secret}` };
  }

  // Perangkat / Staff: Get MY permanent QR status & MY active 12-hour work session
  if (method === 'GET' && pathname === '/api/absensi/my-session') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const nowSec = Math.floor(Date.now() / 1000);
    db.prepare(`
      UPDATE absensi_sesi_kerja
      SET is_active = 0, ended_at_epoch = COALESCE(ended_at_epoch, expires_at_epoch)
      WHERE is_active = 1 AND expires_at_epoch <= ?
    `).run(nowSec);

    const myQr = db
      .prepare('SELECT id, qr_uid, label_nama, label_jabatan, is_active, created_at FROM perangkat_qr_codes WHERE user_id = ?')
      .get(authUser.sub);

    const activeSes = db
      .prepare('SELECT * FROM absensi_sesi_kerja WHERE user_id = ? AND is_active = 1 AND expires_at_epoch > ? ORDER BY id DESC LIMIT 1')
      .get(authUser.sub, nowSec);

    const cfg = db.prepare('SELECT * FROM pengaturan_absensi WHERE id = 1').get();

    return sendJson(res, 200, {
      success: true,
      data: {
        has_permanent_qr: Boolean(myQr),
        qr_active: myQr ? Number(myQr.is_active) === 1 : false,
        qr_uid: myQr ? myQr.qr_uid : null,
        active_work_session: activeSes
          ? {
              ...activeSes,
              remaining_seconds: Math.max(0, Number(activeSes.expires_at_epoch) - nowSec),
            }
          : null,
        durasi_sesi_jam: cfg ? Number(cfg.durasi_sesi_jam) : 12,
        server_now_epoch: nowSec,
      },
    });
  }

  // Admin: List all officials + their permanent QR + live 12h work session status + recent work session history
  if (method === 'GET' && pathname === '/api/admin/qr-perangkat') {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    syncPemerintahanToUsers();
    const nowSec = Math.floor(Date.now() / 1000);
    db.prepare(`
      UPDATE absensi_sesi_kerja
      SET is_active = 0, ended_at_epoch = COALESCE(ended_at_epoch, expires_at_epoch)
      WHERE is_active = 1 AND expires_at_epoch <= ?
    `).run(nowSec);

    const staffUsers = db
      .prepare('SELECT id, username, nipd, full_name, jabatan, role, aktif FROM users ORDER BY id ASC')
      .all();
    const qrRows = db.prepare('SELECT * FROM perangkat_qr_codes').all();
    const activeSessions = db
      .prepare('SELECT * FROM absensi_sesi_kerja WHERE is_active = 1 AND expires_at_epoch > ?')
      .all(nowSec);
    const recentSessions = db
      .prepare(`
        SELECT s.*, u.full_name, u.jabatan, u.nipd
        FROM absensi_sesi_kerja s
        JOIN users u ON u.id = s.user_id
        ORDER BY s.id DESC LIMIT 40
      `)
      .all();
    const settings =
      db.prepare('SELECT * FROM pengaturan_absensi WHERE id = 1').get() || {
        durasi_sesi_jam: 12,
        jam_masuk_baku: '08:00',
        toleransi_menit: 15,
      };

    const staffWithQr = staffUsers.map((u) => {
      const qr = qrRows.find((q) => Number(q.user_id) === Number(u.id)) || null;
      const ses =
        activeSessions.find((s) => Number(s.user_id) === Number(u.id)) || null;
      const totalSessions = db
        .prepare('SELECT COUNT(*) AS c FROM absensi_sesi_kerja WHERE user_id = ?')
        .get(u.id).c;
      return {
        user_id: u.id,
        username: u.username,
        nipd: u.nipd || '-',
        full_name: u.full_name,
        jabatan: u.jabatan,
        role: u.role,
        user_aktif: Number(u.aktif) === 1,
        has_qr: Boolean(qr),
        qr: qr
          ? {
              id: qr.id,
              qr_uid: qr.qr_uid,
              qr_token: qr.qr_token,
              is_active: Number(qr.is_active) === 1,
              revoked_count: qr.revoked_count,
              created_at: qr.created_at,
              updated_at: qr.updated_at,
            }
          : null,
        active_session: ses
          ? {
              session_uid: ses.session_uid,
              waktu_mulai: ses.waktu_mulai,
              waktu_berakhir: ses.waktu_berakhir,
              durasi_jam: ses.durasi_jam,
              status_kehadiran: ses.status_kehadiran,
              remaining_seconds: Math.max(0, Number(ses.expires_at_epoch) - nowSec),
            }
          : null,
        total_sesi_tercatat: totalSessions,
      };
    });

    return sendJson(res, 200, {
      success: true,
      data: {
        settings,
        server_now_epoch: nowSec,
        perangkat: staffWithQr,
        recent_work_sessions: recentSessions,
      },
    });
  }

  // Admin: Generate permanent QR for 1 official, selected officials (`user_ids: [...]`), OR ALL officials (`all: true`)
  // Optional `regenerate: true` revokes old leaked QR and issues a new permanent QR.
  if (method === 'POST' && pathname === '/api/admin/qr-perangkat/generate') {
    const admin = requireAdmin(req, res);
    if (!admin) return;

    syncPemerintahanToUsers();
    const { fields } = await parseRequestBody(req);
    const regenerate = fields.regenerate === true || fields.regenerate === '1';
    const generateAll =
      fields.all === true || fields.all === '1' || fields.mode === 'all';
    let targetIds = [];

    if (generateAll) {
      targetIds = db
        .prepare('SELECT id FROM users WHERE aktif = 1 ORDER BY id ASC')
        .all()
        .map((r) => Number(r.id));
    } else if (Array.isArray(fields.user_ids)) {
      targetIds = fields.user_ids.map(Number).filter((n) => Number.isInteger(n) && n > 0);
    } else if (fields.user_id) {
      targetIds = [Number(fields.user_id)];
    }

    if (targetIds.length === 0) {
      return sendError(res, 400, 'Pilih minimal satu perangkat desa untuk dibuatkan QR Code.');
    }

    const waktuStr = nowLocalIso();
    let createdCount = 0;
    let skippedExistingCount = 0;

    for (const uid of targetIds) {
      const u = db.prepare('SELECT * FROM users WHERE id = ?').get(uid);
      if (!u) continue;
      const existingQr = db
        .prepare('SELECT * FROM perangkat_qr_codes WHERE user_id = ?')
        .get(uid);

      if (existingQr && !regenerate) {
        // Keep existing permanent QR unchanged! Just ensure it's active if requested.
        skippedExistingCount++;
        continue;
      }

      const { qrUid, qrToken } = generatePermanentStaffQrToken();
      if (existingQr && regenerate) {
        db.prepare(`
          UPDATE perangkat_qr_codes
          SET qr_uid = ?, qr_token = ?, label_nama = ?, label_jabatan = ?,
              is_active = 1, revoked_count = revoked_count + 1, updated_at = ?
          WHERE id = ?
        `).run(qrUid, qrToken, u.full_name, u.jabatan, waktuStr, existingQr.id);
        createdCount++;
      } else {
        db.prepare(`
          INSERT INTO perangkat_qr_codes (
            user_id, qr_uid, qr_token, label_nama, label_jabatan,
            is_active, created_by, created_at, updated_at
          )
          VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?)
        `).run(uid, qrUid, qrToken, u.full_name, u.jabatan, admin.sub, waktuStr, waktuStr);
        createdCount++;
      }
    }

    return sendJson(res, 201, {
      success: true,
      message:
        createdCount > 0
          ? `Berhasil menerbitkan ${createdCount} QR Permanen Perangkat Desa${skippedExistingCount > 0 ? ` (${skippedExistingCount} QR lama tetap dipertahankan)` : ''}.`
          : `Seluruh ${skippedExistingCount} perangkat terpilih sudah memiliki QR Permanen aktif.`,
      data: { created_count: createdCount, kept_existing_count: skippedExistingCount },
    });
  }

  // Admin: Toggle Active / Inactive status of a permanent QR (`PATCH /api/admin/qr-perangkat/:id/toggle`)
  const toggleQrMatch = pathname.match(/^\/api\/admin\/qr-perangkat\/(\d+)\/toggle$/);
  if (method === 'PATCH' && toggleQrMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const qrId = Number(toggleQrMatch[1]);
    const existing = db.prepare('SELECT * FROM perangkat_qr_codes WHERE id = ?').get(qrId);
    if (!existing) return sendError(res, 404, 'Data QR perangkat tidak ditemukan.');
    const { fields } = await parseRequestBody(req);
    const nextActive =
      fields.is_active !== undefined
        ? fields.is_active
          ? 1
          : 0
        : existing.is_active === 1
          ? 0
          : 1;
    db.prepare(
      'UPDATE perangkat_qr_codes SET is_active = ?, updated_at = ? WHERE id = ?'
    ).run(nextActive, nowLocalIso(), qrId);
    return sendJson(res, 200, {
      success: true,
      message: nextActive
        ? `QR Permanen milik ${existing.label_nama} diaktifkan kembali.`
        : `QR Permanen milik ${existing.label_nama} dinonaktifkan.`,
      data: { id: qrId, is_active: Boolean(nextActive) },
    });
  }

  // Admin: Update Work Session Settings (e.g. 12-hour max work session duration, start time, tolerance)
  if (method === 'PUT' && pathname === '/api/admin/qr-perangkat/settings') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const { fields } = await parseRequestBody(req);
    const durasi = Number(fields.durasi_sesi_jam ?? 12);
    if (!Number.isInteger(durasi) || durasi < 1 || durasi > 24) {
      return sendError(res, 400, 'Durasi sesi kerja harus antara 1 sampai 24 jam (standar 12 jam).');
    }
    const jamMasuk = String(fields.jam_masuk_baku || '08:00').trim();
    const toleransi = Math.max(0, Number(fields.toleransi_menit ?? 15));
    db.prepare(`
      INSERT INTO pengaturan_absensi (id, durasi_sesi_jam, jam_masuk_baku, toleransi_menit, updated_at)
      VALUES (1, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        durasi_sesi_jam = excluded.durasi_sesi_jam,
        jam_masuk_baku = excluded.jam_masuk_baku,
        toleransi_menit = excluded.toleransi_menit,
        updated_at = excluded.updated_at
    `).run(durasi, jamMasuk, toleransi, nowLocalIso());
    return sendJson(res, 200, {
      success: true,
      message: `Konfigurasi sesi kerja (${durasi} jam) berhasil disimpan.`,
      data: { durasi_sesi_jam: durasi, jam_masuk_baku: jamMasuk, toleransi_menit: toleransi },
    });
  }

  return sendError(res, 404, `Endpoint ${method} ${pathname} tidak ditemukan.`);
}

module.exports = { handleRequest, buildRotatingQrToken, verifyRotatingQrToken };
