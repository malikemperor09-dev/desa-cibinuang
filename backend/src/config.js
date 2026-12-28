'use strict';

const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const ROOT_DIR = path.resolve(__dirname, '..');

function loadEnvFile(filePath) {
  if (!fs.existsSync(filePath)) return;
  const content = fs.readFileSync(filePath, 'utf8');
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eqIndex = line.indexOf('=');
    if (eqIndex <= 0) continue;
    const key = line.slice(0, eqIndex).trim();
    let value = line.slice(eqIndex + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    if (process.env[key] === undefined) {
      process.env[key] = value;
    }
  }
}

loadEnvFile(path.join(ROOT_DIR, '.env'));

function resolveFromRoot(p, fallbackRelative) {
  const target = p || fallbackRelative;
  if (target === ':memory:') return ':memory:';
  return path.isAbsolute(target) ? target : path.resolve(ROOT_DIR, target);
}

// Generate an ephemeral secret only for local dev when JWT_SECRET is not set.
let jwtSecret = process.env.JWT_SECRET;
if (!jwtSecret || jwtSecret.trim() === '') {
  if (
    process.env.NODE_ENV === 'production' &&
    process.env.REQUIRE_PRODUCTION_SECRET === 'true'
  ) {
    throw new Error(
      '[FATAL] JWT_SECRET wajib diset di environment variable pada mode production!'
    );
  }
  jwtSecret = crypto.randomBytes(32).toString('hex');
  if (process.env.NODE_ENV !== 'test') {
    console.warn(
      '[WARN] JWT_SECRET belum diset di .env — menggunakan secret sementara (token reset saat server restart).'
    );
  }
}

const config = {
  rootDir: ROOT_DIR,
  nodeEnv: process.env.NODE_ENV || 'development',
  host: process.env.HOST || '0.0.0.0',
  port: Number(process.env.PORT || 3000),
  jwtSecret,
  jwtExpiresInSeconds: Number(process.env.JWT_EXPIRES_IN_SECONDS || 60 * 60 * 24), // 24 jam
  dbPath: resolveFromRoot(process.env.DB_PATH, './data/desa_cibinuang.db'),
  backupDir: resolveFromRoot(process.env.BACKUP_DIR, './data/backups'),
  uploadDir: resolveFromRoot(process.env.UPLOAD_DIR, './uploads'),
  maxUploadBytes: Number(process.env.MAX_UPLOAD_BYTES || 5 * 1024 * 1024),
  maxJsonBytes: Number(process.env.MAX_JSON_BYTES || 8 * 1024 * 1024),
  corsOrigin: process.env.CORS_ORIGIN || '*',
  seedSampleCitizens: process.env.SEED_SAMPLE_CITIZENS === 'true',
  office: {
    name: process.env.OFFICE_NAME || 'Balai Desa Cibinuang',
    lat: Number(process.env.OFFICE_LAT || -6.9978426),
    lng: Number(process.env.OFFICE_LNG || 108.4732955),
    radiusMeters: Number(process.env.OFFICE_RADIUS_METERS || 100),
  },
};

module.exports = config;
