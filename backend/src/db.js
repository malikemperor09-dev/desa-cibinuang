'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const config = require('./config');

let dbInstance = null;

function ensureDir(dirPath) {
  if (!fs.existsSync(dirPath)) {
    fs.mkdirSync(dirPath, { recursive: true });
  }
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
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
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
      created_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now', 'localtime'))
    );

    CREATE TABLE IF NOT EXISTS absensi (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      jenis TEXT NOT NULL CHECK (jenis IN ('MASUK', 'PULANG')),
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      jarak_meter REAL NOT NULL,
      lokasi_valid INTEGER NOT NULL DEFAULT 0,
      foto_url TEXT,
      catatan TEXT,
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

module.exports = { getDb, closeDb, initSchema };
