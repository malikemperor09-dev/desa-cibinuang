'use strict';

const config = require('./config');
const { getDb } = require('./db');
const { verifyPassword, signToken, extractBearerUser } = require('./auth');
const {
  sendJson,
  sendError,
  parseRequestBody,
  saveImageBuffer,
  saveBase64Image,
  serveUploadedFile,
  deleteUploadedFile,
  haversineMeters,
  maskNik,
  generateCode,
  formatIndonesianDate,
} = require('./utils');

const VALID_SURAT_STATUS = ['Menunggu', 'Proses', 'Siap', 'Selesai', 'Ditolak'];
const VALID_PENGADUAN_STATUS = ['Menunggu', 'Diproses', 'Ditindaklanjuti', 'Selesai', 'Ditolak'];
const VALID_PEM_LEVEL = ['top', 'mid', 'sub'];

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
    sendError(res, 401, 'Silakan login terlebih dahulu (token tidak valid atau tidak ada).');
    return null;
  }
  return user;
}

function requireAdmin(req, res) {
  const user = requireAuth(req, res);
  if (!user) return null;
  if (user.role !== 'admin') {
    sendError(res, 403, 'Akses ditolak. Hanya admin desa yang dapat melakukan aksi ini.');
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

  // Static uploads
  if (method === 'GET' && pathname.startsWith('/uploads/')) {
    const filename = decodeURIComponent(pathname.slice('/uploads/'.length));
    serveUploadedFile(res, filename);
    return;
  }

  // Health check
  if (method === 'GET' && (pathname === '/api/health' || pathname === '/')) {
    return sendJson(res, 200, {
      success: true,
      service: 'Desa Cibinuang API',
      status: 'ok',
      timestamp: new Date().toISOString(),
    });
  }

  // ==================== PUBLIC INFO DESA ====================
  if (method === 'GET' && pathname === '/api/profil') {
    const row = db.prepare('SELECT * FROM profil_desa WHERE id = 1').get();
    return sendJson(res, 200, { success: true, data: formatProfilRow(row) });
  }

  if (method === 'GET' && pathname === '/api/pemerintahan') {
    const rows = db
      .prepare('SELECT * FROM pemerintahan ORDER BY urutan ASC, id ASC')
      .all();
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
    const row = db.prepare('SELECT * FROM lembaga WHERE id = ?').get(Number(lembagaDetailMatch[1]));
    if (!row) return sendError(res, 404, 'Lembaga desa tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: formatLembagaRow(row) });
  }

  if (method === 'GET' && pathname === '/api/berita') {
    const limitParam = Number(url.searchParams.get('limit') || 0);
    const search = (url.searchParams.get('q') || '').trim();
    const showAll = url.searchParams.get('all') === '1' && Boolean(extractBearerUser(req));

    const where = [];
    const params = [];
    if (!showAll) where.push('is_published = 1');
    if (search) {
      where.push('(judul LIKE ? OR snippet LIKE ? OR isi_lengkap LIKE ?)');
      params.push(`%${search}%`, `%${search}%`, `%${search}%`);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const limitSql = limitParam > 0 && Number.isInteger(limitParam) ? `LIMIT ${Math.min(limitParam, 100)}` : '';
    const rows = db
      .prepare(`SELECT * FROM berita ${whereSql} ORDER BY id DESC ${limitSql}`)
      .all(...params);
    return sendJson(res, 200, { success: true, data: rows });
  }

  const beritaDetailMatch = pathname.match(/^\/api\/berita\/(\d+)$/);
  if (method === 'GET' && beritaDetailMatch) {
    const row = db.prepare('SELECT * FROM berita WHERE id = ?').get(Number(beritaDetailMatch[1]));
    if (!row) return sendError(res, 404, 'Berita tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: row });
  }

  if (method === 'GET' && pathname === '/api/agenda') {
    const rows = db.prepare('SELECT * FROM agenda ORDER BY id DESC').all();
    return sendJson(res, 200, { success: true, data: rows });
  }

  if (method === 'GET' && pathname === '/api/jenis-surat') {
    const rows = db.prepare('SELECT * FROM jenis_surat WHERE aktif = 1 ORDER BY id ASC').all();
    return sendJson(res, 200, { success: true, data: rows });
  }

  // ==================== LAYANAN MANDIRI / SURAT ====================
  if (method === 'GET' && pathname === '/api/surat') {
    const user = extractBearerUser(req);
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
        nik: user ? r.nik : maskNik(r.nik),
        no_wa: user ? r.no_wa : undefined,
        tanggal_label: formatTanggalIndoFromIso(r.created_at),
      }));
    return sendJson(res, 200, { success: true, data: rows });
  }

  const suratKodeMatch = pathname.match(/^\/api\/surat\/([^/]+)$/);
  if (method === 'GET' && suratKodeMatch) {
    const user = extractBearerUser(req);
    const param = decodeURIComponent(suratKodeMatch[1]);
    const row = /^\d+$/.test(param)
      ? db.prepare('SELECT * FROM pengajuan_surat WHERE id = ?').get(Number(param))
      : db.prepare('SELECT * FROM pengajuan_surat WHERE UPPER(kode_surat) = UPPER(?)').get(param);
    if (!row) return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');
    return sendJson(res, 200, {
      success: true,
      data: {
        ...row,
        nik: user ? row.nik : maskNik(row.nik),
        no_wa: user ? row.no_wa : undefined,
        tanggal_label: formatTanggalIndoFromIso(row.created_at),
      },
    });
  }

  if (method === 'POST' && pathname === '/api/surat') {
    const { fields } = await parseRequestBody(req);
    const jenisSurat = String(fields.jenis_surat || '').trim();
    const namaLengkap = String(fields.nama_lengkap || '').trim();
    const nik = String(fields.nik || '').replace(/\s+/g, '');
    const noWa = String(fields.no_wa || '').trim();
    const keperluan = String(fields.keperluan || '').trim();

    if (!jenisSurat || !namaLengkap || !nik || !noWa || !keperluan) {
      return sendError(res, 400, 'Semua field (jenis_surat, nama_lengkap, nik, no_wa, keperluan) wajib diisi.');
    }
    if (!/^\d{16}$/.test(nik)) {
      return sendError(res, 400, 'NIK harus berupa 16 digit angka.');
    }

    const kodeSurat = generateCode(db, 'pengajuan_surat', 'kode_surat', 'SRT');
    const info = db
      .prepare(`
        INSERT INTO pengajuan_surat (kode_surat, jenis_surat, nama_lengkap, nik, no_wa, keperluan, status)
        VALUES (?, ?, ?, ?, ?, ?, 'Proses')
      `)
      .run(kodeSurat, jenisSurat, namaLengkap, nik, noWa, keperluan);

    const created = db.prepare('SELECT * FROM pengajuan_surat WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: `Permohonan ${jenisSurat} berhasil dikirim dengan kode ${kodeSurat}.`,
      data: {
        ...created,
        nik: maskNik(created.nik),
        tanggal_label: formatTanggalIndoFromIso(created.created_at),
      },
    });
  }

  // ==================== PENGADUAN WARGA ====================
  if (method === 'GET' && pathname === '/api/pengaduan') {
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
        tanggal_label: formatTanggalIndoFromIso(r.created_at),
      }));
    return sendJson(res, 200, { success: true, data: rows });
  }

  const pengaduanKodeMatch = pathname.match(/^\/api\/pengaduan\/([^/]+)$/);
  if (method === 'GET' && pengaduanKodeMatch) {
    const param = decodeURIComponent(pengaduanKodeMatch[1]);
    const row = /^\d+$/.test(param)
      ? db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(Number(param))
      : db.prepare('SELECT * FROM pengaduan WHERE UPPER(kode_laporan) = UPPER(?)').get(param);
    if (!row) return sendError(res, 404, 'Laporan pengaduan tidak ditemukan.');
    return sendJson(res, 200, {
      success: true,
      data: { ...row, tanggal_label: formatTanggalIndoFromIso(row.created_at) },
    });
  }

  if (method === 'POST' && pathname === '/api/pengaduan') {
    const { fields, files } = await parseRequestBody(req);
    const kategori = String(fields.kategori || '').trim();
    const pesan = String(fields.pesan || '').trim();
    const namaPelapor = String(fields.nama_pelapor || 'Warga Desa Cibinuang').trim();
    const noWa = fields.no_wa ? String(fields.no_wa).trim() : null;

    if (!kategori || !pesan) {
      return sendError(res, 400, 'Kategori dan isi laporan pengaduan wajib diisi.');
    }

    const fotoUrl = parseFotoFromRequest(fields, files, 'pengaduan');
    const kodeLaporan = generateCode(db, 'pengaduan', 'kode_laporan', 'LPR');

    const info = db
      .prepare(`
        INSERT INTO pengaduan (kode_laporan, kategori, pesan, nama_pelapor, no_wa, foto_url, status)
        VALUES (?, ?, ?, ?, ?, ?, 'Diproses')
      `)
      .run(kodeLaporan, kategori, pesan, namaPelapor, noWa, fotoUrl);

    const created = db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, {
      success: true,
      message: `Pengaduan berhasil dikirim dengan kode ${kodeLaporan}.`,
      data: { ...created, tanggal_label: formatTanggalIndoFromIso(created.created_at) },
    });
  }

  // ==================== AUTH ====================
  if (method === 'POST' && pathname === '/api/auth/login') {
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
      .prepare('SELECT id, username, nipd, full_name, jabatan, role, aktif, created_at FROM users WHERE id = ?')
      .get(authUser.sub);
    if (!user) return sendError(res, 404, 'User tidak ditemukan.');
    return sendJson(res, 200, { success: true, data: { user, office: config.office } });
  }

  // ==================== ABSENSI PERANGKAT DESA ====================
  if (method === 'POST' && pathname === '/api/absensi/verify-location') {
    const authUser = requireAuth(req, res);
    if (!authUser) return;

    const { fields } = await parseRequestBody(req);
    const lat = Number(fields.latitude);
    const lng = Number(fields.longitude);

    if (!Number.isFinite(lat) || !Number.isFinite(lng) || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      return sendError(res, 400, 'Koordinat latitude/longitude tidak valid.');
    }

    const jarakMeter = haversineMeters(lat, lng, config.office.lat, config.office.lng);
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
      return sendError(res, 400, 'Koordinat GPS (latitude & longitude) wajib dikirim.');
    }

    const jarakMeter = haversineMeters(lat, lng, config.office.lat, config.office.lng);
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
      return sendError(res, 400, 'Foto selfie bukti kehadiran wajib dilampirkan.');
    }

    const info = db
      .prepare(`
        INSERT INTO absensi (user_id, jenis, latitude, longitude, jarak_meter, lokasi_valid, foto_url, catatan)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      `)
      .run(authUser.sub, jenis, lat, lng, jarakMeter, lokasiValid, fotoUrl, catatan);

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
              SELECT a.*, u.full_name, u.jabatan, u.username
              FROM absensi a
              JOIN users u ON u.id = a.user_id
              ORDER BY a.id DESC
              LIMIT 100
            `)
            .all()
        : db
            .prepare(`
              SELECT a.*, u.full_name, u.jabatan, u.username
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

    const summary = {
      total_surat: db.prepare('SELECT COUNT(*) AS c FROM pengajuan_surat').get().c,
      surat_proses: db.prepare("SELECT COUNT(*) AS c FROM pengajuan_surat WHERE status IN ('Menunggu', 'Proses')").get().c,
      surat_siap: db.prepare("SELECT COUNT(*) AS c FROM pengajuan_surat WHERE status = 'Siap'").get().c,
      total_pengaduan: db.prepare('SELECT COUNT(*) AS c FROM pengaduan').get().c,
      pengaduan_aktif: db.prepare("SELECT COUNT(*) AS c FROM pengaduan WHERE status IN ('Menunggu', 'Diproses', 'Ditindaklanjuti')").get().c,
      total_berita: db.prepare('SELECT COUNT(*) AS c FROM berita').get().c,
      total_agenda: db.prepare('SELECT COUNT(*) AS c FROM agenda').get().c,
      total_absensi: db.prepare('SELECT COUNT(*) AS c FROM absensi').get().c,
    };
    return sendJson(res, 200, { success: true, data: summary });
  }

  // Surat status update & delete
  const adminSuratStatusMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)\/status$/);
  if (method === 'PATCH' && adminSuratStatusMatch) {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const id = Number(adminSuratStatusMatch[1]);
    const existing = db.prepare('SELECT * FROM pengajuan_surat WHERE id = ?').get(id);
    if (!existing) return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');

    const { fields } = await parseRequestBody(req);
    const status = String(fields.status || '').trim();
    const catatan = fields.catatan_admin !== undefined ? String(fields.catatan_admin) : existing.catatan_admin;
    if (!VALID_SURAT_STATUS.includes(status)) {
      return sendError(res, 400, `Status tidak valid. Pilih salah satu: ${VALID_SURAT_STATUS.join(', ')}.`);
    }

    db.prepare(`
      UPDATE pengajuan_surat
      SET status = ?, catatan_admin = ?, updated_at = datetime('now', 'localtime')
      WHERE id = ?
    `).run(status, catatan, id);

    const updated = db.prepare('SELECT * FROM pengajuan_surat WHERE id = ?').get(id);
    return sendJson(res, 200, { success: true, message: 'Status surat diperbarui.', data: updated });
  }

  const adminSuratDeleteMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)$/);
  if (method === 'DELETE' && adminSuratDeleteMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const resDel = db.prepare('DELETE FROM pengajuan_surat WHERE id = ?').run(Number(adminSuratDeleteMatch[1]));
    if (resDel.changes === 0) return sendError(res, 404, 'Pengajuan surat tidak ditemukan.');
    return sendJson(res, 200, { success: true, message: 'Pengajuan surat dihapus.' });
  }

  // Pengaduan status update & delete
  const adminPengaduanStatusMatch = pathname.match(/^\/api\/admin\/pengaduan\/(\d+)\/status$/);
  if (method === 'PATCH' && adminPengaduanStatusMatch) {
    const authUser = requireAuth(req, res);
    if (!authUser) return;
    const id = Number(adminPengaduanStatusMatch[1]);
    const existing = db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(id);
    if (!existing) return sendError(res, 404, 'Pengaduan tidak ditemukan.');

    const { fields } = await parseRequestBody(req);
    const status = String(fields.status || '').trim();
    const tanggapan = fields.tanggapan_admin !== undefined ? String(fields.tanggapan_admin) : existing.tanggapan_admin;
    if (!VALID_PENGADUAN_STATUS.includes(status)) {
      return sendError(res, 400, `Status tidak valid. Pilih salah satu: ${VALID_PENGADUAN_STATUS.join(', ')}.`);
    }

    db.prepare(`
      UPDATE pengaduan
      SET status = ?, tanggapan_admin = ?, updated_at = datetime('now', 'localtime')
      WHERE id = ?
    `).run(status, tanggapan, id);

    const updated = db.prepare('SELECT * FROM pengaduan WHERE id = ?').get(id);
    return sendJson(res, 200, { success: true, message: 'Status pengaduan diperbarui.', data: updated });
  }

  const adminPengaduanDeleteMatch = pathname.match(/^\/api\/admin\/pengaduan\/(\d+)$/);
  if (method === 'DELETE' && adminPengaduanDeleteMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const id = Number(adminPengaduanDeleteMatch[1]);
    const existing = db.prepare('SELECT foto_url FROM pengaduan WHERE id = ?').get(id);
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
      fields.snippet || (isiLengkap.length > 100 ? `${isiLengkap.slice(0, 100)}...` : isiLengkap)
    ).trim();
    if (!judul || !isiLengkap) return sendError(res, 400, 'Judul dan isi berita wajib diisi.');
    const gambarUrl = parseFotoFromRequest(fields, files, 'berita');
    const info = db
      .prepare(`
        INSERT INTO berita (judul, tanggal, snippet, isi_lengkap, gambar_url, is_published)
        VALUES (?, ?, ?, ?, ?, ?)
      `)
      .run(judul, tanggal, snippet, isiLengkap, gambarUrl, fields.is_published === false ? 0 : 1);
    const created = db.prepare('SELECT * FROM berita WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, { success: true, message: 'Berita berhasil ditambahkan.', data: created });
  }

  const adminBeritaMatch = pathname.match(/^\/api\/admin\/berita\/(\d+)$/);
  if (adminBeritaMatch) {
    const id = Number(adminBeritaMatch[1]);
    if (method === 'PUT') {
      const authUser = requireAuth(req, res);
      if (!authUser) return;
      const existing = db.prepare('SELECT * FROM berita WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Berita tidak ditemukan.');
      const { fields } = await parseRequestBody(req);
      db.prepare(`
        UPDATE berita
        SET judul = ?, tanggal = ?, snippet = ?, isi_lengkap = ?, is_published = ?,
            updated_at = datetime('now', 'localtime')
        WHERE id = ?
      `).run(
        fields.judul !== undefined ? String(fields.judul).trim() : existing.judul,
        fields.tanggal !== undefined ? String(fields.tanggal).trim() : existing.tanggal,
        fields.snippet !== undefined ? String(fields.snippet).trim() : existing.snippet,
        fields.isi_lengkap !== undefined ? String(fields.isi_lengkap).trim() : existing.isi_lengkap,
        fields.is_published !== undefined ? (fields.is_published ? 1 : 0) : existing.is_published,
        id
      );
      const updated = db.prepare('SELECT * FROM berita WHERE id = ?').get(id);
      return sendJson(res, 200, { success: true, message: 'Berita diperbarui.', data: updated });
    }
    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const existing = db.prepare('SELECT gambar_url FROM berita WHERE id = ?').get(id);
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
    if (!judul || !waktuLabel) return sendError(res, 400, 'Judul dan waktu agenda wajib diisi.');
    const info = db
      .prepare('INSERT INTO agenda (judul, waktu_label, lokasi, deskripsi) VALUES (?, ?, ?, ?)')
      .run(judul, waktuLabel, fields.lokasi || null, fields.deskripsi || null);
    const created = db.prepare('SELECT * FROM agenda WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, { success: true, message: 'Agenda ditambahkan.', data: created });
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
      db.prepare('UPDATE agenda SET judul = ?, waktu_label = ?, lokasi = ?, deskripsi = ? WHERE id = ?').run(
        fields.judul !== undefined ? String(fields.judul).trim() : existing.judul,
        fields.waktu_label !== undefined ? String(fields.waktu_label).trim() : existing.waktu_label,
        fields.lokasi !== undefined ? fields.lokasi : existing.lokasi,
        fields.deskripsi !== undefined ? fields.deskripsi : existing.deskripsi,
        id
      );
      const updated = db.prepare('SELECT * FROM agenda WHERE id = ?').get(id);
      return sendJson(res, 200, { success: true, message: 'Agenda diperbarui.', data: updated });
    }
    if (method === 'DELETE') {
      const admin = requireAdmin(req, res);
      if (!admin) return;
      const resDel = db.prepare('DELETE FROM agenda WHERE id = ?').run(id);
      if (resDel.changes === 0) return sendError(res, 404, 'Agenda tidak ditemukan.');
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
    return sendJson(res, 200, { success: true, message: 'Profil desa diperbarui.', data: formatProfilRow(updated) });
  }

  // Pemerintahan CRUD (admin)
  if (method === 'POST' && pathname === '/api/admin/pemerintahan') {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const { fields } = await parseRequestBody(req);
    const nama = String(fields.nama || '').trim();
    const jabatan = String(fields.jabatan || '').trim();
    const level = VALID_PEM_LEVEL.includes(fields.level) ? fields.level : 'sub';
    const urutan = Number(fields.urutan || 0);
    if (!nama || !jabatan) return sendError(res, 400, 'Nama dan jabatan wajib diisi.');
    const info = db
      .prepare('INSERT INTO pemerintahan (nama, jabatan, level, urutan) VALUES (?, ?, ?, ?)')
      .run(nama, jabatan, level, urutan);
    const created = db.prepare('SELECT * FROM pemerintahan WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, { success: true, message: 'Perangkat desa ditambahkan.', data: created });
  }

  const adminPemMatch = pathname.match(/^\/api\/admin\/pemerintahan\/(\d+)$/);
  if (adminPemMatch) {
    const admin = requireAdmin(req, res);
    if (!admin) return;
    const id = Number(adminPemMatch[1]);
    if (method === 'PUT') {
      const existing = db.prepare('SELECT * FROM pemerintahan WHERE id = ?').get(id);
      if (!existing) return sendError(res, 404, 'Data perangkat desa tidak ditemukan.');
      const { fields } = await parseRequestBody(req);
      db.prepare('UPDATE pemerintahan SET nama = ?, jabatan = ?, level = ?, urutan = ? WHERE id = ?').run(
        fields.nama !== undefined ? String(fields.nama).trim() : existing.nama,
        fields.jabatan !== undefined ? String(fields.jabatan).trim() : existing.jabatan,
        VALID_PEM_LEVEL.includes(fields.level) ? fields.level : existing.level,
        fields.urutan !== undefined ? Number(fields.urutan) : existing.urutan,
        id
      );
      const updated = db.prepare('SELECT * FROM pemerintahan WHERE id = ?').get(id);
      return sendJson(res, 200, { success: true, message: 'Data diperbarui.', data: updated });
    }
    if (method === 'DELETE') {
      const resDel = db.prepare('DELETE FROM pemerintahan WHERE id = ?').run(id);
      if (resDel.changes === 0) return sendError(res, 404, 'Data tidak ditemukan.');
      return sendJson(res, 200, { success: true, message: 'Data dihapus.' });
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
      return sendError(res, 400, 'Nama, pimpinan, dan deskripsi lembaga wajib diisi.');
    }
    const pengurusJson = Array.isArray(fields.pengurus) ? JSON.stringify(fields.pengurus) : '[]';
    const info = db
      .prepare('INSERT INTO lembaga (nama, pimpinan, deskripsi, pengurus_json, urutan) VALUES (?, ?, ?, ?, ?)')
      .run(nama, pimpinan, deskripsi, pengurusJson, Number(fields.urutan || 0));
    const created = db.prepare('SELECT * FROM lembaga WHERE id = ?').get(info.lastInsertRowid);
    return sendJson(res, 201, { success: true, message: 'Lembaga ditambahkan.', data: formatLembagaRow(created) });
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
      db.prepare('UPDATE lembaga SET nama = ?, pimpinan = ?, deskripsi = ?, pengurus_json = ?, urutan = ? WHERE id = ?').run(
        fields.nama !== undefined ? String(fields.nama).trim() : existing.nama,
        fields.pimpinan !== undefined ? String(fields.pimpinan).trim() : existing.pimpinan,
        fields.deskripsi !== undefined ? String(fields.deskripsi).trim() : existing.deskripsi,
        pengurusJson,
        fields.urutan !== undefined ? Number(fields.urutan) : existing.urutan,
        id
      );
      const updated = db.prepare('SELECT * FROM lembaga WHERE id = ?').get(id);
      return sendJson(res, 200, { success: true, message: 'Lembaga diperbarui.', data: formatLembagaRow(updated) });
    }
    if (method === 'DELETE') {
      const resDel = db.prepare('DELETE FROM lembaga WHERE id = ?').run(id);
      if (resDel.changes === 0) return sendError(res, 404, 'Lembaga tidak ditemukan.');
      return sendJson(res, 200, { success: true, message: 'Lembaga dihapus.' });
    }
  }

  return sendError(res, 404, `Endpoint ${method} ${pathname} tidak ditemukan.`);
}

module.exports = { handleRequest };
