'use strict';

/**
 * Skrip Ekspor & Restore Cadangan Logis JSON untuk Supabase PostgreSQL Free Tier (Rp0/bln).
 * Karena paket Supabase Free tidak menyediakan automated PITR backup, skrip ini memungkinkan
 * operator desa mencadangkan dan memulihkan seluruh 11 tabel layanan desa ke komputer lokal.
 *
 * Penggunaan:
 *   SUPABASE_URL=https://xxx.supabase.co SUPABASE_SERVICE_ROLE_KEY=eyJ... node src/supabase_backup.js export
 *   SUPABASE_URL=https://xxx.supabase.co SUPABASE_SERVICE_ROLE_KEY=eyJ... node src/supabase_backup.js restore <path-file.json>
 */

const fs = require('node:fs');
const path = require('node:path');
const config = require('./config');

const TABLES_IN_ORDER = [
  'profil_desa',
  'pemerintahan',
  'lembaga',
  'berita',
  'agenda',
  'jenis_surat',
  'umkm',
  'pengajuan_surat',
  'pengaduan',
  'absensi',
  'absensi_status_harian',
];

async function runSupabaseBackupCli() {
  const supabaseUrl = (process.env.SUPABASE_URL || '').replace(/\/+$/, '');
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY || '';
  const mode = process.argv[2] || 'export';

  if (!supabaseUrl || !serviceKey) {
    console.error(
      '[GAGAL] Set environment variable SUPABASE_URL dan SUPABASE_SERVICE_ROLE_KEY terlebih dahulu.'
    );
    process.exit(1);
  }

  const headers = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    'Content-Type': 'application/json',
  };

  if (mode === 'restore') {
    const fileArg = process.argv[3];
    if (!fileArg || !fs.existsSync(fileArg)) {
      console.error('Penggunaan: node src/supabase_backup.js restore <file-backup.json>');
      process.exit(1);
    }
    const parsed = JSON.parse(fs.readFileSync(fileArg, 'utf8'));
    const tables = parsed.tables || {};
    for (const table of TABLES_IN_ORDER) {
      const rows = tables[table];
      if (!Array.isArray(rows) || rows.length === 0) continue;
      const res = await fetch(`${supabaseUrl}/rest/v1/${table}`, {
        method: 'POST',
        headers: {
          ...headers,
          Prefer: 'resolution=merge-duplicates',
        },
        body: JSON.stringify(rows),
      });
      if (!res.ok) {
        const txt = await res.text();
        console.error(`[GAGAL] Restore tabel ${table} (${res.status}): ${txt}`);
        process.exit(1);
      }
      console.log(`[OK] Tabel ${table}: ${rows.length} baris dipulihkan.`);
    }
    console.log('[SELESAI] Seluruh data backup berhasil dipulihkan ke Supabase PostgreSQL.');
    return;
  }

  // Default: export
  const dump = {
    exported_at: new Date().toISOString(),
    source: supabaseUrl,
    tables: {},
  };

  for (const table of TABLES_IN_ORDER) {
    const res = await fetch(`${supabaseUrl}/rest/v1/${table}?select=*`, { headers });
    if (!res.ok) {
      const txt = await res.text();
      console.error(`[GAGAL] Ekspor tabel ${table} (${res.status}): ${txt}`);
      process.exit(1);
    }
    dump.tables[table] = await res.json();
    console.log(`[OK] Tabel ${table}: ${dump.tables[table].length} baris dicadangkan.`);
  }

  fs.mkdirSync(config.backupDir, { recursive: true });
  const ts = new Date().toISOString().replace(/[:.]/g, '-');
  const outPath = path.resolve(config.backupDir, `supabase_pg_backup_${ts}.json`);
  fs.writeFileSync(outPath, JSON.stringify(dump, null, 2), 'utf8');
  console.log(`[SELESAI] File backup tersimpan di: ${outPath}`);
}

if (require.main === module) {
  runSupabaseBackupCli().catch((err) => {
    console.error('[FATAL]', err);
    process.exit(1);
  });
}
