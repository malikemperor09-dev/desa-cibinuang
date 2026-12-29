'use strict';

const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const config = require('./config');

let dbInstance = null;

function ensureDir(dirPath) {
  if (!fs.existsSync(dirPath)) {
    fs.mkdirSync(dirPath, { recursive: true });
  }
}

function getColumnNames(db, tableName) {
  const rows = db.prepare(`PRAGMA table_info(${tableName})`).all();
  return new Set(rows.map((r) => r.name));
}

function addColumnIfMissing(db, tableName, columnName, columnDefSql) {
  const cols = getColumnNames(db, tableName);
  if (!cols.has(columnName)) {
    db.exec(`ALTER TABLE ${tableName} ADD COLUMN ${columnName} ${columnDefSql}`);
  }
}

function generateSecurePin(digits = 6) {
  const max = 10 ** digits;
  const min = 10 ** (digits - 1);
  return String(crypto.randomInt(min, max));
}

function generateSecureReferenceCode(prefix) {
  const year = new Date().getFullYear();
  const token = crypto.randomBytes(4).toString('hex').toUpperCase();
  return `CBN-${prefix}-${year}-${token}`;
}

function runMigrations(db) {
  // 1. Safe migration for `pemerintahan` (photo, short description, contact, active toggle, updated_at)
  addColumnIfMissing(db, 'pemerintahan', 'deskripsi', "TEXT DEFAULT ''");
  addColumnIfMissing(db, 'pemerintahan', 'kontak', "TEXT DEFAULT ''");
  addColumnIfMissing(db, 'pemerintahan', 'aktif', 'INTEGER NOT NULL DEFAULT 1');
  addColumnIfMissing(
    db,
    'pemerintahan',
    'updated_at',
    "TEXT DEFAULT ''"
  );

  // 2. Safe migration for `absensi` to support QR Code sessions & work-hour lateness tracking
  //    while preserving legacy GPS + selfie records untouched.
  addColumnIfMissing(db, 'absensi', 'metode', "TEXT NOT NULL DEFAULT 'GPS'");
  addColumnIfMissing(db, 'absensi', 'qr_session_id', 'INTEGER');
  addColumnIfMissing(db, 'absensi', 'tanggal', 'TEXT');
  addColumnIfMissing(db, 'absensi', 'status_kehadiran', "TEXT NOT NULL DEFAULT 'Hadir'");
  addColumnIfMissing(db, 'absensi', 'terlambat_menit', 'INTEGER NOT NULL DEFAULT 0');

  // Backfill `tanggal` on existing attendance rows where null
  db.exec(`
    UPDATE absensi
    SET tanggal = substr(waktu_absen, 1, 10)
    WHERE tanggal IS NULL OR tanggal = '';
  `);

  // 3. Safe migration for `pengajuan_surat` & `pengaduan` privacy-by-design tracking PIN & status history
  addColumnIfMissing(db, 'pengajuan_surat', 'pin_lacak', 'TEXT');
  addColumnIfMissing(db, 'pengajuan_surat', 'riwayat_json', "TEXT NOT NULL DEFAULT '[]'");
  addColumnIfMissing(db, 'pengaduan', 'pin_lacak', 'TEXT');
  addColumnIfMissing(db, 'pengaduan', 'riwayat_json', "TEXT NOT NULL DEFAULT '[]'");

  // Backfill tracking PIN & initial history for pre-existing records without losing data
  const oldSurat = db
    .prepare("SELECT id, status, created_at FROM pengajuan_surat WHERE pin_lacak IS NULL OR pin_lacak = ''")
    .all();
  const updateSuratBackfill = db.prepare(
    'UPDATE pengajuan_surat SET pin_lacak = ?, riwayat_json = ? WHERE id = ?'
  );
  for (const row of oldSurat) {
    const history = JSON.stringify([
      {
        status: row.status || 'Proses',
        waktu: row.created_at,
        keterangan: 'Permohonan tercatat di sistem Desa Cibinuang.',
      },
    ]);
    updateSuratBackfill.run(generateSecurePin(6), history, row.id);
  }

  const oldPengaduan = db
    .prepare("SELECT id, status, created_at FROM pengaduan WHERE pin_lacak IS NULL OR pin_lacak = ''")
    .all();
  const updatePengaduanBackfill = db.prepare(
    'UPDATE pengaduan SET pin_lacak = ?, riwayat_json = ? WHERE id = ?'
  );
  for (const row of oldPengaduan) {
    const history = JSON.stringify([
      {
        status: row.status || 'Diproses',
        waktu: row.created_at,
        keterangan: 'Laporan pengaduan diterima sistem Desa Cibinuang.',
      },
    ]);
    updatePengaduanBackfill.run(generateSecurePin(6), history, row.id);
  }

  // 4. New tables for QR Code Attendance Sessions & Admin Managed Attendance Status (Izin/Cuti/Dinas Luar/Sakit)
  db.exec(`
    CREATE TABLE IF NOT EXISTS qr_absensi_sessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_code TEXT NOT NULL UNIQUE,
      session_secret TEXT NOT NULL,
      judul_sesi TEXT NOT NULL DEFAULT 'Presensi Harian Perangkat Desa',
      jenis TEXT NOT NULL DEFAULT 'MASUK' CHECK (jenis IN ('MASUK', 'PULANG')),
      tanggal TEXT NOT NULL,
      jam_batas_tepat TEXT NOT NULL DEFAULT '08:00',
      durasi_jam INTEGER NOT NULL DEFAULT 8 CHECK (durasi_jam >= 8 AND durasi_jam <= 12),
      rotation_seconds INTEGER NOT NULL DEFAULT 60,
      created_by INTEGER NOT NULL,
      starts_at_epoch INTEGER NOT NULL,
      expires_at_epoch INTEGER NOT NULL,
      ended_at_epoch INTEGER,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      ended_at TEXT,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS absensi_status_harian (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      tanggal TEXT NOT NULL,
      status TEXT NOT NULL CHECK (status IN ('Hadir', 'Terlambat', 'Izin', 'Sakit', 'Cuti', 'Dinas Luar', 'Libur', 'Belum Hadir')),
      keterangan TEXT DEFAULT '',
      updated_by INTEGER,
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      UNIQUE(user_id, tanggal),
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE INDEX IF NOT EXISTS idx_qr_session_active ON qr_absensi_sessions(is_active, expires_at_epoch);
    CREATE INDEX IF NOT EXISTS idx_absensi_qr_session ON absensi(qr_session_id, user_id);
    CREATE INDEX IF NOT EXISTS idx_absensi_tanggal ON absensi(tanggal);
    CREATE INDEX IF NOT EXISTS idx_status_harian_tgl ON absensi_status_harian(tanggal, user_id);

    CREATE TABLE IF NOT EXISTS umkm (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama TEXT NOT NULL,
      kategori TEXT NOT NULL,
      pelaku_usaha TEXT NOT NULL,
      lokasi TEXT NOT NULL DEFAULT 'Desa Cibinuang',
      deskripsi TEXT NOT NULL,
      info_unggulan TEXT DEFAULT '',
      kontak_wa TEXT DEFAULT '',
      foto_url TEXT,
      urutan INTEGER NOT NULL DEFAULT 0,
      aktif INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE INDEX IF NOT EXISTS idx_umkm_aktif ON umkm(aktif, urutan);

    CREATE TABLE IF NOT EXISTS galeri_foto (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      judul TEXT NOT NULL,
      deskripsi TEXT NOT NULL DEFAULT '',
      kategori TEXT NOT NULL DEFAULT 'Kegiatan desa',
      penempatan TEXT NOT NULL DEFAULT 'galeri',
      foto_url TEXT NOT NULL,
      storage_path TEXT,
      urutan INTEGER NOT NULL DEFAULT 0,
      is_featured INTEGER NOT NULL DEFAULT 0,
      aktif INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE INDEX IF NOT EXISTS idx_galeri_aktif ON galeri_foto(aktif, kategori, urutan);

    CREATE TABLE IF NOT EXISTS pengaturan_absensi (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      durasi_sesi_jam INTEGER NOT NULL DEFAULT 12 CHECK (durasi_sesi_jam >= 1 AND durasi_sesi_jam <= 24),
      jam_masuk_baku TEXT NOT NULL DEFAULT '08:00',
      toleransi_menit INTEGER NOT NULL DEFAULT 15,
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    INSERT OR IGNORE INTO pengaturan_absensi (id, durasi_sesi_jam, jam_masuk_baku, toleransi_menit)
    VALUES (1, 12, '08:00', 15);

    CREATE TABLE IF NOT EXISTS perangkat_qr_codes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER UNIQUE REFERENCES users(id) ON DELETE CASCADE,
      pemerintahan_id INTEGER REFERENCES pemerintahan(id) ON DELETE SET NULL,
      qr_uid TEXT NOT NULL UNIQUE,
      qr_token TEXT NOT NULL UNIQUE,
      label_nama TEXT NOT NULL,
      label_jabatan TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      revoked_count INTEGER NOT NULL DEFAULT 0,
      created_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE INDEX IF NOT EXISTS idx_perangkat_qr_token ON perangkat_qr_codes(qr_token);

    CREATE TABLE IF NOT EXISTS absensi_sesi_kerja (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_uid TEXT NOT NULL UNIQUE,
      user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
      qr_id INTEGER NOT NULL REFERENCES perangkat_qr_codes(id) ON DELETE CASCADE,
      absensi_id INTEGER REFERENCES absensi(id) ON DELETE SET NULL,
      tanggal_mulai TEXT NOT NULL,
      waktu_mulai TEXT NOT NULL,
      waktu_berakhir TEXT NOT NULL,
      starts_at_epoch INTEGER NOT NULL,
      expires_at_epoch INTEGER NOT NULL,
      ended_at_epoch INTEGER,
      durasi_jam INTEGER NOT NULL DEFAULT 12,
      status_kehadiran TEXT NOT NULL DEFAULT 'Hadir',
      terlambat_menit INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE INDEX IF NOT EXISTS idx_sesi_kerja_active ON absensi_sesi_kerja(user_id, is_active, expires_at_epoch);
  `);

  addColumnIfMissing(db, 'absensi', 'perangkat_qr_id', 'INTEGER');
  addColumnIfMissing(db, 'absensi', 'work_session_id', 'INTEGER');
}

function initSchema(db) {
  db.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA foreign_keys = ON;

    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL UNIQUE,
      nipd TEXT,
      password_hash TEXT NOT NULL,
      full_name TEXT NOT NULL,
      jabatan TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'perangkat' CHECK (role IN ('admin', 'perangkat')),
      aktif INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS profil_desa (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      nama_desa TEXT NOT NULL,
      kecamatan TEXT NOT NULL,
      kabupaten TEXT NOT NULL,
      provinsi TEXT NOT NULL,
      email TEXT,
      telepon TEXT,
      alamat TEXT,
      sejarah TEXT NOT NULL,
      visi TEXT NOT NULL,
      misi TEXT NOT NULL,
      batas_utara TEXT,
      batas_selatan TEXT,
      batas_barat TEXT,
      batas_timur TEXT,
      latitude REAL,
      longitude REAL,
      statistik_json TEXT NOT NULL,
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS pemerintahan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama TEXT NOT NULL,
      jabatan TEXT NOT NULL,
      level TEXT NOT NULL DEFAULT 'sub' CHECK (level IN ('top', 'mid', 'sub')),
      urutan INTEGER NOT NULL DEFAULT 0,
      foto_url TEXT,
      deskripsi TEXT DEFAULT '',
      kontak TEXT DEFAULT '',
      aktif INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS lembaga (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama TEXT NOT NULL,
      pimpinan TEXT NOT NULL,
      deskripsi TEXT NOT NULL,
      pengurus_json TEXT NOT NULL DEFAULT '[]',
      urutan INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS berita (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      judul TEXT NOT NULL,
      tanggal TEXT NOT NULL,
      snippet TEXT NOT NULL,
      isi_lengkap TEXT NOT NULL,
      gambar_url TEXT,
      is_published INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS agenda (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      judul TEXT NOT NULL,
      waktu_label TEXT NOT NULL,
      lokasi TEXT,
      deskripsi TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS jenis_surat (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kode TEXT NOT NULL UNIQUE,
      nama TEXT NOT NULL,
      deskripsi TEXT NOT NULL,
      aktif INTEGER NOT NULL DEFAULT 1
    );

    CREATE TABLE IF NOT EXISTS pengajuan_surat (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kode_surat TEXT NOT NULL UNIQUE,
      jenis_surat TEXT NOT NULL,
      nama_lengkap TEXT NOT NULL,
      nik TEXT NOT NULL,
      no_wa TEXT NOT NULL,
      keperluan TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'Menunggu'
        CHECK (status IN ('Menunggu', 'Proses', 'Siap', 'Selesai', 'Ditolak')),
      catatan_admin TEXT,
      pin_lacak TEXT,
      riwayat_json TEXT NOT NULL DEFAULT '[]',
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS pengaduan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kode_laporan TEXT NOT NULL UNIQUE,
      kategori TEXT NOT NULL,
      pesan TEXT NOT NULL,
      nama_pelapor TEXT,
      no_wa TEXT,
      foto_url TEXT,
      status TEXT NOT NULL DEFAULT 'Menunggu'
        CHECK (status IN ('Menunggu', 'Diproses', 'Ditindaklanjuti', 'Selesai', 'Ditolak')),
      tanggapan_admin TEXT,
      pin_lacak TEXT,
      riwayat_json TEXT NOT NULL DEFAULT '[]',
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS absensi (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      jenis TEXT NOT NULL CHECK (jenis IN ('MASUK', 'PULANG')),
      latitude REAL NOT NULL DEFAULT 0,
      longitude REAL NOT NULL DEFAULT 0,
      jarak_meter REAL NOT NULL DEFAULT 0,
      lokasi_valid INTEGER NOT NULL DEFAULT 0,
      foto_url TEXT,
      catatan TEXT,
      metode TEXT NOT NULL DEFAULT 'GPS',
      qr_session_id INTEGER,
      tanggal TEXT,
      status_kehadiran TEXT NOT NULL DEFAULT 'Hadir',
      terlambat_menit INTEGER NOT NULL DEFAULT 0,
      waktu_absen TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE INDEX IF NOT EXISTS idx_surat_kode ON pengajuan_surat(kode_surat);
    CREATE INDEX IF NOT EXISTS idx_surat_status ON pengajuan_surat(status);
    CREATE INDEX IF NOT EXISTS idx_pengaduan_kode ON pengaduan(kode_laporan);
    CREATE INDEX IF NOT EXISTS idx_pengaduan_status ON pengaduan(status);
    CREATE INDEX IF NOT EXISTS idx_absensi_user ON absensi(user_id);
    CREATE INDEX IF NOT EXISTS idx_berita_pub ON berita(is_published);
  `);

  runMigrations(db);
}

function getDb() {
  if (dbInstance) return dbInstance;
  if (config.dbPath !== ':memory:') {
    ensureDir(path.dirname(config.dbPath));
  }
  dbInstance = new DatabaseSync(config.dbPath);
  initSchema(dbInstance);
  return dbInstance;
}

function closeDb() {
  if (dbInstance) {
    dbInstance.close();
    dbInstance = null;
  }
}

function createDatabaseBackup(reason = 'manual') {
  const db = getDb();
  if (config.dbPath === ':memory:') {
    return {
      filename: 'memory-snapshot.db',
      fullPath: ':memory:',
      sizeBytes: 0,
      createdAt: new Date().toISOString(),
      reason,
    };
  }
  ensureDir(config.backupDir);
  const ts = new Date().toISOString().replace(/[:.]/g, '-');
  const safeReason = String(reason || 'manual').replace(/[^a-zA-Z0-9_-]/g, '');
  const filename = `desa_cibinuang_${safeReason}_${ts}.db`;
  const destPath = path.resolve(config.backupDir, filename);
  const escapedPath = destPath.replace(/'/g, "''");
  // SQLite online consistent snapshot without locking active WAL readers
  db.exec(`VACUUM INTO '${escapedPath}'`);
  const stat = fs.statSync(destPath);
  return {
    filename,
    fullPath: destPath,
    sizeBytes: stat.size,
    createdAt: new Date().toISOString(),
    reason: safeReason,
  };
}

function listDatabaseBackups() {
  if (!fs.existsSync(config.backupDir)) return [];
  return fs
    .readdirSync(config.backupDir)
    .filter((f) => f.endsWith('.db'))
    .map((filename) => {
      const fullPath = path.resolve(config.backupDir, filename);
      const stat = fs.statSync(fullPath);
      return {
        filename,
        size_bytes: stat.size,
        size_kb: Math.round((stat.size / 1024) * 10) / 10,
        created_at: stat.mtime.toISOString(),
      };
    })
    .sort((a, b) => (a.created_at < b.created_at ? 1 : -1));
}

module.exports = {
  getDb,
  closeDb,
  initSchema,
  runMigrations,
  generateSecurePin,
  generateSecureReferenceCode,
  createDatabaseBackup,
  listDatabaseBackups,
};
