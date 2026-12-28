'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const tmpUploadDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cibinuang-uploads-'));

process.env.NODE_ENV = 'test';
process.env.DB_PATH = ':memory:';
process.env.UPLOAD_DIR = tmpUploadDir;
process.env.JWT_SECRET = 'test-secret-key-for-desa-cibinuang-123456';
process.env.OFFICE_LAT = '-6.9978426';
process.env.OFFICE_LNG = '108.4732955';
process.env.OFFICE_RADIUS_METERS = '100';

const { createServer } = require('../src/server');
const { getDb, closeDb } = require('../src/db');

// Valid 1x1 transparent PNG
const SAMPLE_PNG_BASE64 =
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

let server;
let baseUrl;
let perangkatToken;
let perangkat2Token;
let adminToken;
let createdSuratCode;
let createdSuratPin;
let createdPengaduanCode;
let createdPengaduanPin;

async function req(method, urlPath, { body, token, headers } = {}) {
  const reqHeaders = { ...(headers || {}) };
  if (token) reqHeaders.Authorization = `Bearer ${token}`;
  let reqBody;
  if (body !== undefined) {
    reqHeaders['Content-Type'] = 'application/json';
    reqBody = JSON.stringify(body);
  }
  const response = await fetch(`${baseUrl}${urlPath}`, {
    method,
    headers: reqHeaders,
    body: reqBody,
  });
  const text = await response.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = { raw: text };
  }
  return { status: response.status, json, text, headers: response.headers };
}

before(async () => {
  server = createServer();
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  baseUrl = `http://127.0.0.1:${port}`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
  closeDb();
  fs.rmSync(tmpUploadDir, { recursive: true, force: true });
});

describe('Desa Cibinuang Backend API & Security Suite', () => {
  it('GET /api/health and /api/app-release return valid payloads', async () => {
    const res = await req('GET', '/api/health');
    assert.equal(res.status, 200);
    assert.equal(res.json.success, true);

    const rel = await req('GET', '/api/app-release');
    assert.equal(rel.status, 200);
    assert.equal(rel.json.success, true);
    assert.equal(typeof rel.json.data.available, 'boolean');
  });

  it('GET public endpoints return seeded desa data', async () => {
    const profil = await req('GET', '/api/profil');
    assert.equal(profil.status, 200);
    assert.equal(profil.json.data.nama_desa, 'Desa Cibinuang');
    assert.equal(profil.json.data.statistik.length, 6);

    const pem = await req('GET', '/api/pemerintahan');
    assert.equal(pem.status, 200);
    assert.equal(pem.json.data.length, 6);

    const lembaga = await req('GET', '/api/lembaga');
    assert.equal(lembaga.status, 200);
    assert.equal(lembaga.json.data.length, 4);

    const berita = await req('GET', '/api/berita?limit=2');
    assert.equal(berita.status, 200);
    assert.equal(berita.json.data.length, 2);

    const agenda = await req('GET', '/api/agenda');
    assert.equal(agenda.status, 200);
    assert.ok(agenda.json.data.length >= 1);

    const jenis = await req('GET', '/api/jenis-surat');
    assert.equal(jenis.status, 200);
    assert.equal(jenis.json.data.length, 3);

    const umkm = await req('GET', '/api/umkm');
    assert.equal(umkm.status, 200);
    assert.equal(umkm.json.data.length, 6);
  });

  it('Auth login rejects wrong password and succeeds for perangkat & admin', async () => {
    const fail = await req('POST', '/api/auth/login', {
      body: { username: 'perangkat', password: 'wrong' },
    });
    assert.equal(fail.status, 401);

    const pRes = await req('POST', '/api/auth/login', {
      body: { username: 'perangkat', password: '123456' },
    });
    assert.equal(pRes.status, 200);
    perangkatToken = pRes.json.data.token;

    const p2Res = await req('POST', '/api/auth/login', {
      body: { username: 'kaur_keuangan', password: '123456' },
    });
    assert.equal(p2Res.status, 200);
    perangkat2Token = p2Res.json.data.token;

    const aRes = await req('POST', '/api/auth/login', {
      body: { username: 'admin', password: 'admin123' },
    });
    assert.equal(aRes.status, 200);
    adminToken = aRes.json.data.token;
  });

  it('Privacy-by-Design: blocks public listing & IDOR on /api/surat and /api/pengaduan', async () => {
    // Public user cannot list all surat or pengaduan
    const pubSuratList = await req('GET', '/api/surat');
    assert.equal(pubSuratList.status, 401);

    const pubPengaduanList = await req('GET', '/api/pengaduan');
    assert.equal(pubPengaduanList.status, 401);

    // Public user cannot fetch record by database ID (IDOR prevention)
    const idorSurat = await req('GET', '/api/surat/1');
    assert.equal(idorSurat.status, 401);

    const idorPengaduan = await req('GET', '/api/pengaduan/1');
    assert.equal(idorPengaduan.status, 401);
  });

  it('POST /api/surat & /api/pengaduan issue secure reference code + PIN, and /api/lacak verifies ownership without leaking PII', async () => {
    const okSurat = await req('POST', '/api/surat', {
      body: {
        jenis_surat: 'Surat Keterangan Domisili',
        nama_lengkap: 'Budi Raharjo',
        nik: '3208011122334455',
        no_wa: '081234567899',
        keperluan: 'Persyaratan kerja',
      },
    });
    assert.equal(okSurat.status, 201);
    assert.match(okSurat.json.data.kode_referensi, /^CBN-SRT-\d{4}-[0-9A-F]{8}$/);
    assert.match(okSurat.json.data.pin_lacak, /^\d{6}$/);
    createdSuratCode = okSurat.json.data.kode_referensi;
    createdSuratPin = okSurat.json.data.pin_lacak;

    // Wrong PIN must be rejected with 403
    const wrongPinTrack = await req('POST', '/api/lacak', {
      body: { kode_referensi: createdSuratCode, verifikasi: '000000' },
    });
    if (createdSuratPin !== '000000') {
      assert.equal(wrongPinTrack.status, 403);
    }

    // Numeric database ID in /api/lacak must fail (404)
    const numericIdor = await req('POST', '/api/lacak', {
      body: { kode_referensi: '1', verifikasi: createdSuratPin },
    });
    assert.equal(numericIdor.status, 404);

    // Correct PIN returns status & history WITHOUT exposing NIK, phone, or applicant full name
    const validTrack = await req('POST', '/api/lacak', {
      body: { kode_referensi: createdSuratCode, verifikasi: createdSuratPin },
    });
    assert.equal(validTrack.status, 200);
    assert.equal(validTrack.json.data.kode_referensi, createdSuratCode);
    assert.equal(validTrack.json.data.nik, undefined);
    assert.equal(validTrack.json.data.no_wa, undefined);
    assert.equal(validTrack.json.data.nama_lengkap, undefined);
    assert.ok(Array.isArray(validTrack.json.data.riwayat));

    // Complaint submission with private photo protection
    const okAdu = await req('POST', '/api/pengaduan', {
      body: {
        kategori: 'Drainase Tersumbat',
        pesan: 'Saluran air di Dusun Kordon meluap.',
        nama_pelapor: 'Pelapor Rahasia',
        no_wa: '081999888777',
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(okAdu.status, 201);
    assert.match(okAdu.json.data.kode_referensi, /^CBN-ADU-\d{4}-[0-9A-F]{8}$/);
    createdPengaduanCode = okAdu.json.data.kode_referensi;
    createdPengaduanPin = okAdu.json.data.pin_lacak;

    // Admin can see full complaint including photo_url; public unauthenticated request to private photo must be 403!
    const adminAduList = await req('GET', '/api/pengaduan', { token: adminToken });
    assert.equal(adminAduList.status, 200);
    const aduItem = adminAduList.json.data.find((x) => x.kode_laporan === createdPengaduanCode);
    assert.ok(aduItem && aduItem.foto_url);

    const unauthPhoto = await fetch(`${baseUrl}${aduItem.foto_url}`);
    assert.equal(unauthPhoto.status, 403);

    const authPhoto = await fetch(`${baseUrl}${aduItem.foto_url}?token=${encodeURIComponent(adminToken)}`);
    assert.equal(authPhoto.status, 200);
  });

  it('Struktur Pemerintahan Full CRUD syncs active/inactive & photo with public endpoint', async () => {
    // Non-admin perangkat cannot create pemerintahan
    const forbid = await req('POST', '/api/admin/pemerintahan', {
      token: perangkatToken,
      body: { nama: 'Tes', jabatan: 'Kasi' },
    });
    assert.equal(forbid.status, 403);

    // Admin creates official with photo & active=1
    const createRes = await req('POST', '/api/admin/pemerintahan', {
      token: adminToken,
      body: {
        nama: 'H. Dedi Kusnadi',
        jabatan: 'Kepala Dusun Cikopo',
        level: 'sub',
        urutan: 7,
        deskripsi: 'Koordinator kewilayahan Dusun Cikopo.',
        kontak: '08122334455',
        aktif: 1,
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(createRes.status, 201);
    const newId = createRes.json.data.id;
    assert.match(createRes.json.data.foto_url, /^\/uploads\/perangkat_.*\.png$/);

    // Public pemerintahan official photo IS publicly viewable
    const pubPhoto = await fetch(`${baseUrl}${createRes.json.data.foto_url}`);
    assert.equal(pubPhoto.status, 200);

    // Public list includes active official (now 7)
    const pubAfterAdd = await req('GET', '/api/pemerintahan');
    assert.equal(pubAfterAdd.json.data.length, 7);

    // Admin deactivates official (aktif = 0)
    const deactivate = await req('PUT', `/api/admin/pemerintahan/${newId}`, {
      token: adminToken,
      body: { aktif: 0 },
    });
    assert.equal(deactivate.status, 200);
    assert.equal(deactivate.json.data.aktif, 0);

    // Public list hides inactive official (back to 6), while admin `?all=1` sees all 7
    const pubAfterHide = await req('GET', '/api/pemerintahan');
    assert.equal(pubAfterHide.json.data.length, 6);

    const adminAll = await req('GET', '/api/pemerintahan?all=1', { token: adminToken });
    assert.equal(adminAll.json.data.length, 7);

    // Admin deletes official
    const delRes = await req('DELETE', `/api/admin/pemerintahan/${newId}`, {
      token: adminToken,
    });
    assert.equal(delRes.status, 200);
  });

  it('QR Attendance System: enforces 8-12h duration, multi-staff scan, duplicate prevention, expiration, and rekap + CSV export', async () => {
    // Reject duration < 8 or > 12 hours
    const badDurLow = await req('POST', '/api/admin/qr-absensi/sessions', {
      token: adminToken,
      body: { durasi_jam: 5, jenis: 'MASUK' },
    });
    assert.equal(badDurLow.status, 400);

    const badDurHigh = await req('POST', '/api/admin/qr-absensi/sessions', {
      token: adminToken,
      body: { durasi_jam: 15, jenis: 'MASUK' },
    });
    assert.equal(badDurHigh.status, 400);

    // Perangkat cannot create QR session
    const forbidQr = await req('POST', '/api/admin/qr-absensi/sessions', {
      token: perangkatToken,
      body: { durasi_jam: 8, jenis: 'MASUK' },
    });
    assert.equal(forbidQr.status, 403);

    // Admin creates 8-hour QR session
    const createSession = await req('POST', '/api/admin/qr-absensi/sessions', {
      token: adminToken,
      body: {
        judul_sesi: 'Presensi Pagi Balai Desa',
        jenis: 'MASUK',
        durasi_jam: 8,
        jam_batas_tepat: '23:59',
      },
    });
    assert.equal(createSession.status, 201);
    const sessionData = createSession.json.data;
    assert.equal(sessionData.durasi_jam, 8);
    assert.equal(sessionData.is_active, true);
    assert.ok(sessionData.qr_token.startsWith('CBNQR.'));

    // Unauthenticated scan fails (401)
    const unauthScan = await req('POST', '/api/absensi/scan-qr', {
      body: { qr_token: sessionData.qr_token },
    });
    assert.equal(unauthScan.status, 401);

    // Invalid QR token fails (400)
    const forgedScan = await req('POST', '/api/absensi/scan-qr', {
      token: perangkatToken,
      body: { qr_token: `${sessionData.qr_token.slice(0, -4)}ffff` },
    });
    assert.equal(forgedScan.status, 400);

    // Perangkat 1 scans QR -> succeeds
    const scan1 = await req('POST', '/api/absensi/scan-qr', {
      token: perangkatToken,
      body: { qr_token: sessionData.qr_token },
    });
    assert.equal(scan1.status, 201);
    assert.equal(scan1.json.data.metode, 'QR');

    // Perangkat 1 scans SAME session again -> blocked (409 ALREADY_ATTENDED)
    const dupScan = await req('POST', '/api/absensi/scan-qr', {
      token: perangkatToken,
      body: { qr_token: sessionData.qr_token },
    });
    assert.equal(dupScan.status, 409);
    assert.equal(dupScan.json.details.code, 'ALREADY_ATTENDED');

    // Perangkat 2 scans SAME QR -> succeeds (shared QR for all eligible staff)
    const scan2 = await req('POST', '/api/absensi/scan-qr', {
      token: perangkat2Token,
      body: { qr_token: sessionData.qr_token },
    });
    assert.equal(scan2.status, 201);

    // Admin sets Izin status for another staff member so they are not counted as absent without reason
    const setIzin = await req('PUT', '/api/admin/absensi/status-harian', {
      token: adminToken,
      body: {
        user_id: 4,
        tanggal: sessionData.tanggal,
        status: 'Dinas Luar',
        keterangan: 'Rapat koordinasi di Kecamatan Kuningan',
      },
    });
    assert.equal(setIzin.status, 200);

    // Check daily rekap & CSV export
    const rekap = await req(
      'GET',
      `/api/admin/absensi/rekap?mode=harian&tanggal=${sessionData.tanggal}`,
      { token: adminToken }
    );
    assert.equal(rekap.status, 200);
    assert.equal(rekap.json.data.summary.hadir, 2);
    assert.equal(rekap.json.data.summary.izin_cuti_dinas, 1);

    const csvRes = await req(
      'GET',
      `/api/admin/absensi/rekap?mode=harian&tanggal=${sessionData.tanggal}&format=csv`,
      { token: adminToken }
    );
    assert.equal(csvRes.status, 200);
    assert.ok(csvRes.text.includes('Nama Perangkat'));

    // Admin manually ends QR session -> subsequent scan by admin/other staff fails with 410 QR_EXPIRED
    const endRes = await req(
      'POST',
      `/api/admin/qr-absensi/sessions/${sessionData.id}/end`,
      { token: adminToken }
    );
    assert.equal(endRes.status, 200);
    assert.equal(endRes.json.data.is_active, false);

    const expiredScan = await req('POST', '/api/absensi/scan-qr', {
      token: adminToken,
      body: { qr_token: sessionData.qr_token },
    });
    assert.equal(expiredScan.status, 410);
    assert.equal(expiredScan.json.details.code, 'QR_EXPIRED');

    // Simulate server-clock expiration check
    const createSession2 = await req('POST', '/api/admin/qr-absensi/sessions', {
      token: adminToken,
      body: { durasi_jam: 12, jenis: 'PULANG' },
    });
    assert.equal(createSession2.status, 201);
    const s2 = createSession2.json.data;
    getDb()
      .prepare('UPDATE qr_absensi_sessions SET expires_at_epoch = ? WHERE id = ?')
      .run(Math.floor(Date.now() / 1000) - 10, s2.id);

    const clockExpiredScan = await req('POST', '/api/absensi/scan-qr', {
      token: adminToken,
      body: { qr_token: s2.qr_token },
    });
    assert.equal(clockExpiredScan.status, 410);
  });

  it('Legacy GPS + Selfie Absensi still works alongside QR attendance', async () => {
    // Reject GPS outside office radius (e.g. > 100m away)
    const farGps = await req('POST', '/api/absensi', {
      token: adminToken,
      body: {
        jenis: 'MASUK',
        latitude: -6.95,
        longitude: 108.45,
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(farGps.status, 400);

    const gpsCreated = await req('POST', '/api/absensi', {
      token: adminToken,
      body: {
        jenis: 'MASUK',
        latitude: -6.9978426,
        longitude: 108.4732955,
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(gpsCreated.status, 201);
    assert.equal(gpsCreated.json.data.metode, 'GPS');
  });

  it('Production Clean Data Policy, UMKM CRUD, Password Change, Rate Limiter, and DB Backup Snapshot work end-to-end', async () => {
    // 1. Clean production seed: no fictional citizen NIK/complaints pre-seeded unless SEED_SAMPLE_CITIZENS=true
    const allSurat = await req('GET', '/api/surat', { token: adminToken });
    assert.equal(allSurat.status, 200);
    assert.equal(
      allSurat.json.data.some((s) => s.nama_lengkap === 'Hendra Gunawan'),
      false
    );

    // 2. UMKM CRUD persists in database & syncs with public GET /api/umkm
    const addUmkm = await req('POST', '/api/admin/umkm', {
      token: adminToken,
      body: {
        nama: 'Kopi Lereng Ciremai Cibinuang',
        kategori: 'Minuman & Komoditas',
        pelaku_usaha: 'Kelompok Tani Cibinuang',
        lokasi: 'Dusun Cikopo',
        deskripsi: 'Biji kopi sangrai hasil kebun warga.',
        info_unggulan: 'Kemasan 200g',
        aktif: 1,
      },
    });
    assert.equal(addUmkm.status, 201);
    const umkmId = addUmkm.json.data.id;

    const pubUmkm = await req('GET', '/api/umkm');
    assert.equal(pubUmkm.json.data.length, 7);

    // Non-admin perangkat cannot delete UMKM
    const forbidDelUmkm = await req('DELETE', `/api/admin/umkm/${umkmId}`, {
      token: perangkatToken,
    });
    assert.equal(forbidDelUmkm.status, 403);

    const delUmkm = await req('DELETE', `/api/admin/umkm/${umkmId}`, {
      token: adminToken,
    });
    assert.equal(delUmkm.status, 200);

    // 3. Password change validation & update
    const shortPw = await req('POST', '/api/auth/change-password', {
      token: perangkat2Token,
      body: { old_password: '123456', new_password: '123' },
    });
    assert.equal(shortPw.status, 400);

    const changePw = await req('POST', '/api/auth/change-password', {
      token: perangkat2Token,
      body: { old_password: '123456', new_password: 'SandiBaruKuat2026!' },
    });
    assert.equal(changePw.status, 200);

    // 4. Admin database backup endpoint (RBAC enforced)
    const forbidBackup = await req('POST', '/api/admin/backups', {
      token: perangkatToken,
    });
    assert.equal(forbidBackup.status, 403);

    const okBackup = await req('POST', '/api/admin/backups', {
      token: adminToken,
    });
    assert.equal(okBackup.status, 201);

    // 5. Security headers & Brute-force Rate Limiting check
    assert.equal(okBackup.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(okBackup.headers.get('x-frame-options'), 'DENY');

    const { resetRateLimiters } = require('../src/utils');
    resetRateLimiters();
    process.env.TEST_RATE_LIMIT = '1';
    try {
      let lastStatus = 200;
      for (let i = 0; i < 11; i++) {
        const r = await req('POST', '/api/auth/login', {
          body: { username: 'admin', password: 'wrong-password' },
        });
        lastStatus = r.status;
      }
      assert.equal(lastStatus, 429);
    } finally {
      delete process.env.TEST_RATE_LIMIT;
      resetRateLimiters();
    }
  });
});
