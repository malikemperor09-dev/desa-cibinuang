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
const { closeDb } = require('../src/db');

// Valid 1x1 transparent PNG
const SAMPLE_PNG_BASE64 =
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

let server;
let baseUrl;
let perangkatToken;
let adminToken;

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
  return { status: response.status, json, headers: response.headers };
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

describe('Desa Cibinuang Backend API', () => {
  it('GET /api/health returns ok', async () => {
    const res = await req('GET', '/api/health');
    assert.equal(res.status, 200);
    assert.equal(res.json.success, true);
    assert.equal(res.json.status, 'ok');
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
    assert.ok(Array.isArray(lembaga.json.data[0].pengurus));

    const berita = await req('GET', '/api/berita?limit=2');
    assert.equal(berita.status, 200);
    assert.equal(berita.json.data.length, 2);

    const agenda = await req('GET', '/api/agenda');
    assert.equal(agenda.status, 200);
    assert.ok(agenda.json.data.length >= 1);

    const jenis = await req('GET', '/api/jenis-surat');
    assert.equal(jenis.status, 200);
    assert.equal(jenis.json.data.length, 3);
  });

  it('POST /api/surat validates NIK and creates masked public record', async () => {
    const bad = await req('POST', '/api/surat', {
      body: {
        jenis_surat: 'Surat Keterangan Domisili',
        nama_lengkap: 'Budi Uji',
        nik: '12345',
        no_wa: '08123456789',
        keperluan: 'Tes',
      },
    });
    assert.equal(bad.status, 400);

    const ok = await req('POST', '/api/surat', {
      body: {
        jenis_surat: 'Surat Keterangan Domisili',
        nama_lengkap: 'Budi Uji',
        nik: '3208011122334455',
        no_wa: '08123456789',
        keperluan: 'Keperluan administrasi',
      },
    });
    assert.equal(ok.status, 201);
    assert.match(ok.json.data.kode_surat, /^SRT-\d{4}-\d{3}$/);
    assert.ok(ok.json.data.nik.includes('*'));

    const publicList = await req('GET', '/api/surat');
    assert.equal(publicList.status, 200);
    const found = publicList.json.data.find((s) => s.kode_surat === ok.json.data.kode_surat);
    assert.ok(found);
    assert.equal(found.no_wa, undefined);
  });

  it('POST /api/pengaduan uploads image and serves it via /uploads/', async () => {
    const res = await req('POST', '/api/pengaduan', {
      body: {
        kategori: 'Jalan Rusak',
        pesan: 'Jalan berlubang di depan pos ronda RT 01.',
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(res.status, 201);
    assert.match(res.json.data.kode_laporan, /^LPR-\d{4}-\d{3}$/);
    assert.match(res.json.data.foto_url, /^\/uploads\/pengaduan_.*\.png$/);

    const imgRes = await fetch(`${baseUrl}${res.json.data.foto_url}`);
    assert.equal(imgRes.status, 200);
    assert.equal(imgRes.headers.get('content-type'), 'image/png');
  });

  it('POST /api/pengaduan supports multipart/form-data upload', async () => {
    const form = new FormData();
    form.append('kategori', 'Penerangan Jalan');
    form.append('pesan', 'Lampu jalan mati di dekat masjid.');
    const pngBytes = Buffer.from(SAMPLE_PNG_BASE64.split(',')[1], 'base64');
    form.append('foto', new Blob([pngBytes], { type: 'image/png' }), 'lampu.png');

    const response = await fetch(`${baseUrl}/api/pengaduan`, {
      method: 'POST',
      body: form,
    });
    const json = await response.json();
    assert.equal(response.status, 201);
    assert.equal(json.data.kategori, 'Penerangan Jalan');
    assert.match(json.data.foto_url, /^\/uploads\/pengaduan_.*\.png$/);
  });

  it('POST /api/pengaduan rejects fake image payload', async () => {
    const res = await req('POST', '/api/pengaduan', {
      body: {
        kategori: 'Tes',
        pesan: 'Tes invalid file',
        foto_base64: 'data:image/png;base64,' + Buffer.from('not-a-real-image').toString('base64'),
      },
    });
    assert.equal(res.status, 400);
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
    assert.equal(pRes.json.data.user.role, 'perangkat');
    perangkatToken = pRes.json.data.token;

    const aRes = await req('POST', '/api/auth/login', {
      body: { username: 'admin', password: 'admin123' },
    });
    assert.equal(aRes.status, 200);
    assert.equal(aRes.json.data.user.role, 'admin');
    adminToken = aRes.json.data.token;

    const me = await req('GET', '/api/auth/me', { token: perangkatToken });
    assert.equal(me.status, 200);
    assert.equal(me.json.data.user.full_name, 'Asep Hendra, S.IP');
  });

  it('Absensi requires auth, validates GPS radius, and records selfie', async () => {
    const unauth = await req('POST', '/api/absensi', { body: { jenis: 'MASUK' } });
    assert.equal(unauth.status, 401);

    const near = await req('POST', '/api/absensi/verify-location', {
      token: perangkatToken,
      body: { latitude: -6.99785, longitude: 108.4733 },
    });
    assert.equal(near.status, 200);
    assert.equal(near.json.data.lokasi_valid, true);

    const far = await req('POST', '/api/absensi/verify-location', {
      token: perangkatToken,
      body: { latitude: -6.9, longitude: 108.4 },
    });
    assert.equal(far.status, 200);
    assert.equal(far.json.data.lokasi_valid, false);

    const rejected = await req('POST', '/api/absensi', {
      token: perangkatToken,
      body: {
        jenis: 'MASUK',
        latitude: -6.9,
        longitude: 108.4,
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(rejected.status, 400);

    const created = await req('POST', '/api/absensi', {
      token: perangkatToken,
      body: {
        jenis: 'MASUK',
        latitude: -6.9978426,
        longitude: 108.4732955,
        foto_base64: SAMPLE_PNG_BASE64,
      },
    });
    assert.equal(created.status, 201);
    assert.equal(created.json.data.jenis, 'MASUK');
    assert.equal(created.json.data.lokasi_valid, 1);

    const history = await req('GET', '/api/absensi', { token: perangkatToken });
    assert.equal(history.status, 200);
    assert.equal(history.json.data.length, 1);
  });

  it('Admin endpoints enforce RBAC and allow status updates', async () => {
    const dashboard = await req('GET', '/api/admin/dashboard', { token: adminToken });
    assert.equal(dashboard.status, 200);
    assert.ok(dashboard.json.data.total_surat >= 3);

    // Perangkat cannot delete berita (admin only)
    const forbid = await req('DELETE', '/api/admin/berita/1', { token: perangkatToken });
    assert.equal(forbid.status, 403);

    // Perangkat can update surat status
    const patchSurat = await req('PATCH', '/api/admin/surat/1/status', {
      token: perangkatToken,
      body: { status: 'Selesai', catatan_admin: 'Sudah diambil pemohon' },
    });
    assert.equal(patchSurat.status, 200);
    assert.equal(patchSurat.json.data.status, 'Selesai');

    // Admin can create & delete berita
    const newBerita = await req('POST', '/api/admin/berita', {
      token: adminToken,
      body: { judul: 'Berita Uji', isi_lengkap: 'Isi berita uji coba backend.' },
    });
    assert.equal(newBerita.status, 201);

    const delBerita = await req('DELETE', `/api/admin/berita/${newBerita.json.data.id}`, {
      token: adminToken,
    });
    assert.equal(delBerita.status, 200);
  });
});
