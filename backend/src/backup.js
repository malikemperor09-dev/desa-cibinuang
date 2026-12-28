'use strict';

const fs = require('node:fs');
const path = require('node:path');
const config = require('./config');
const { createDatabaseBackup, closeDb, getDb } = require('./db');

function runCli() {
  const args = process.argv.slice(2);
  const mode = args[0] || 'backup';

  if (mode === 'restore') {
    const sourceFile = args[1];
    if (!sourceFile) {
      console.error('Penggunaan: npm run restore -- <path-ke-file-backup.db>');
      process.exit(1);
    }
    const resolvedSrc = path.resolve(process.cwd(), sourceFile);
    if (!fs.existsSync(resolvedSrc)) {
      console.error(`[GAGAL] File backup tidak ditemukan: ${resolvedSrc}`);
      process.exit(1);
    }
    closeDb();
    fs.mkdirSync(path.dirname(config.dbPath), { recursive: true });
    // Safety pre-restore backup if active DB exists
    if (fs.existsSync(config.dbPath)) {
      const safetyCopy = `${config.dbPath}.pre_restore_${Date.now()}.bak`;
      fs.copyFileSync(config.dbPath, safetyCopy);
      console.log(`[INFO] Salinan pengaman sebelum restore dibuat: ${safetyCopy}`);
    }
    // Remove stale WAL/SHM files before restoring snapshot
    for (const suffix of ['-wal', '-shm']) {
      const walPath = `${config.dbPath}${suffix}`;
      if (fs.existsSync(walPath)) fs.unlinkSync(walPath);
    }
    fs.copyFileSync(resolvedSrc, config.dbPath);
    // Verify SQLite integrity
    const db = getDb();
    const check = db.prepare('PRAGMA integrity_check').get();
    closeDb();
    console.log('[OK] Pemulihan database berhasil:', config.dbPath);
    console.log('[OK] Hasil integrity_check:', check);
    return;
  }

  const snap = createDatabaseBackup(args[1] || 'cli');
  closeDb();
  console.log('[OK] Snapshot backup database berhasil dibuat:');
  console.log(`     File   : ${snap.fullPath}`);
  console.log(`     Ukuran : ${(snap.sizeBytes / 1024).toFixed(1)} KB`);
  console.log(`     Waktu  : ${snap.createdAt}`);
}

if (require.main === module) {
  runCli();
}

module.exports = { runCli };
