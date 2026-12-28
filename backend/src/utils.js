'use strict';

const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const config = require('./config');

const MIME_BY_EXT = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
};

const EXT_BY_MIME = {
  'image/jpeg': '.jpg',
  'image/jpg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
  'image/gif': '.gif',
};

function setSecurityAndCorsHeaders(res, reqOrigin = '') {
  const allowedRaw = String(config.corsOrigin || '*').trim();
  if (allowedRaw === '*') {
    res.setHeader('Access-Control-Allow-Origin', '*');
  } else {
    const allowedList = allowedRaw
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    if (reqOrigin && allowedList.includes(reqOrigin)) {
      res.setHeader('Access-Control-Allow-Origin', reqOrigin);
      res.setHeader('Vary', 'Origin');
    } else if (allowedList.length > 0) {
      res.setHeader('Access-Control-Allow-Origin', allowedList[0]);
      res.setHeader('Vary', 'Origin');
    }
  }
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('Access-Control-Max-Age', '86400');

  // Production HTTP Security Headers
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Permissions-Policy', 'camera=(self), geolocation=(self), microphone=()');
  if (config.nodeEnv === 'production') {
    res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
  }
}

function setCorsHeaders(res, reqOrigin = '') {
  setSecurityAndCorsHeaders(res, reqOrigin);
}

// ==================== IN-MEMORY SLIDING WINDOW RATE LIMITER ====================
const _rateBuckets = new Map();

function checkRateLimit(bucketKey, maxRequests, windowMs) {
  if (process.env.NODE_ENV === 'test' && process.env.TEST_RATE_LIMIT !== '1') {
    return { allowed: true, remaining: maxRequests, retryAfterSec: 0 };
  }
  const now = Date.now();
  let entry = _rateBuckets.get(bucketKey);
  if (!entry || now >= entry.resetAt) {
    entry = { count: 0, resetAt: now + windowMs };
    _rateBuckets.set(bucketKey, entry);
  }
  entry.count += 1;
  if (_rateBuckets.size > 5000) {
    for (const [k, v] of _rateBuckets.entries()) {
      if (now >= v.resetAt) _rateBuckets.delete(k);
    }
  }
  if (entry.count > maxRequests) {
    return {
      allowed: false,
      remaining: 0,
      retryAfterSec: Math.max(1, Math.ceil((entry.resetAt - now) / 1000)),
    };
  }
  return {
    allowed: true,
    remaining: Math.max(0, maxRequests - entry.count),
    retryAfterSec: 0,
  };
}

function resetRateLimiters() {
  _rateBuckets.clear();
}

function getClientIp(req) {
  const xff = req.headers['x-forwarded-for'];
  if (typeof xff === 'string' && xff.trim().length > 0) {
    return xff.split(',')[0].trim();
  }
  return (req.socket && req.socket.remoteAddress) || 'unknown';
}

function sendJson(res, statusCode, payload) {
  setCorsHeaders(res);
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'X-Content-Type-Options': 'nosniff',
  });
  res.end(body);
}

function sendError(res, statusCode, message, details = undefined) {
  const payload = { success: false, message };
  if (details !== undefined) payload.details = details;
  sendJson(res, statusCode, payload);
}

function readRawBody(req, maxBytes = config.maxJsonBytes) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        const err = new Error('Ukuran payload melebihi batas maksimum.');
        err.statusCode = 413;
        reject(err);
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

async function parseJsonBody(req) {
  const raw = await readRawBody(req, config.maxJsonBytes);
  if (!raw.length) return {};
  try {
    return JSON.parse(raw.toString('utf8'));
  } catch {
    const err = new Error('Format JSON tidak valid.');
    err.statusCode = 400;
    throw err;
  }
}

/**
 * Simple multipart/form-data parser using Node built-ins (no external deps).
 * Returns { fields: Record<string, string>, files: Record<string, { filename, mimeType, buffer }> }
 */
async function parseMultipartBody(req) {
  const contentType = req.headers['content-type'] || '';
  const match = contentType.match(/boundary=(?:"([^"]+)"|([^;]+))/i);
  if (!match) {
    const err = new Error('Boundary multipart/form-data tidak ditemukan.');
    err.statusCode = 400;
    throw err;
  }
  const boundary = `--${match[1] || match[2]}`;
  const raw = await readRawBody(req, config.maxUploadBytes + 1024 * 1024);
  const boundaryBuf = Buffer.from(boundary);

  const fields = {};
  const files = {};

  let pos = raw.indexOf(boundaryBuf);
  while (pos !== -1) {
    pos += boundaryBuf.length;
    if (raw[pos] === 45 && raw[pos + 1] === 45) break; // closing "--"
    if (raw[pos] === 13 && raw[pos + 1] === 10) pos += 2; // CRLF

    const headerEnd = raw.indexOf(Buffer.from('\r\n\r\n'), pos);
    if (headerEnd === -1) break;

    const headerText = raw.slice(pos, headerEnd).toString('utf8');
    const bodyStart = headerEnd + 4;
    const nextBoundary = raw.indexOf(boundaryBuf, bodyStart);
    if (nextBoundary === -1) break;

    let bodyEnd = nextBoundary;
    if (raw[bodyEnd - 2] === 13 && raw[bodyEnd - 1] === 10) bodyEnd -= 2;
    const partBody = raw.slice(bodyStart, bodyEnd);

    const nameMatch = headerText.match(/name="([^"]+)"/i);
    const filenameMatch = headerText.match(/filename="([^"]*)"/i);
    const ctMatch = headerText.match(/Content-Type:\s*([^\r\n]+)/i);

    if (nameMatch) {
      const fieldName = nameMatch[1];
      if (filenameMatch && filenameMatch[1]) {
        files[fieldName] = {
          filename: path.basename(filenameMatch[1]),
          mimeType: (ctMatch ? ctMatch[1].trim() : 'application/octet-stream').toLowerCase(),
          buffer: partBody,
        };
      } else {
        fields[fieldName] = partBody.toString('utf8');
      }
    }

    pos = nextBoundary;
  }

  return { fields, files };
}

async function parseRequestBody(req) {
  const ct = (req.headers['content-type'] || '').toLowerCase();
  if (ct.includes('multipart/form-data')) {
    return parseMultipartBody(req);
  }
  const fields = await parseJsonBody(req);
  return { fields, files: {} };
}

function detectImageExtension(buffer) {
  if (!buffer || buffer.length < 12) return null;
  // JPEG: FF D8 FF
  if (buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) return '.jpg';
  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47
  ) {
    return '.png';
  }
  // GIF: GIF87a / GIF89a
  if (buffer[0] === 0x47 && buffer[1] === 0x49 && buffer[2] === 0x46) return '.gif';
  // WEBP: RIFF....WEBP
  if (
    buffer.slice(0, 4).toString('ascii') === 'RIFF' &&
    buffer.slice(8, 12).toString('ascii') === 'WEBP'
  ) {
    return '.webp';
  }
  return null;
}

function ensureUploadDir() {
  if (!fs.existsSync(config.uploadDir)) {
    fs.mkdirSync(config.uploadDir, { recursive: true });
  }
}

function saveImageBuffer(buffer, prefix = 'img') {
  if (!buffer || buffer.length === 0) return null;
  if (buffer.length > config.maxUploadBytes) {
    const err = new Error(
      `Ukuran gambar terlalu besar (maksimal ${Math.round(config.maxUploadBytes / (1024 * 1024))} MB).`
    );
    err.statusCode = 413;
    throw err;
  }

  const detectedExt = detectImageExtension(buffer);
  if (!detectedExt) {
    const err = new Error('Format file harus berupa gambar valid (JPG, PNG, WEBP, atau GIF).');
    err.statusCode = 400;
    throw err;
  }

  ensureUploadDir();
  const safeName = `${prefix}_${Date.now()}_${crypto.randomBytes(6).toString('hex')}${detectedExt}`;
  const destPath = path.join(config.uploadDir, safeName);
  fs.writeFileSync(destPath, buffer);
  return `/uploads/${safeName}`;
}

function saveBase64Image(base64Input, prefix = 'img') {
  if (!base64Input || typeof base64Input !== 'string') return null;
  let cleaned = base64Input.trim();
  let declaredMime = null;
  const dataUriMatch = cleaned.match(/^data:([^;]+);base64,(.+)$/s);
  if (dataUriMatch) {
    declaredMime = dataUriMatch[1].toLowerCase();
    cleaned = dataUriMatch[2];
    if (!EXT_BY_MIME[declaredMime]) {
      const err = new Error('Tipe MIME gambar tidak didukung.');
      err.statusCode = 400;
      throw err;
    }
  }
  const buffer = Buffer.from(cleaned, 'base64');
  return saveImageBuffer(buffer, prefix);
}

function serveUploadedFile(res, filename) {
  const safeBase = path.basename(filename);
  if (safeBase !== filename || safeBase.includes('..')) {
    sendError(res, 400, 'Nama file tidak valid.');
    return;
  }
  const filePath = path.resolve(config.uploadDir, safeBase);
  const uploadRoot = path.resolve(config.uploadDir);
  if (!filePath.startsWith(uploadRoot + path.sep)) {
    sendError(res, 403, 'Akses ditolak.');
    return;
  }
  if (!fs.existsSync(filePath)) {
    sendError(res, 404, 'File tidak ditemukan.');
    return;
  }
  const ext = path.extname(filePath).toLowerCase();
  const mime = MIME_BY_EXT[ext] || 'application/octet-stream';
  const stat = fs.statSync(filePath);
  setCorsHeaders(res);
  res.writeHead(200, {
    'Content-Type': mime,
    'Content-Length': stat.size,
    'Cache-Control': 'public, max-age=86400',
    'X-Content-Type-Options': 'nosniff',
  });
  fs.createReadStream(filePath).pipe(res);
}

function deleteUploadedFile(fotoUrl) {
  if (!fotoUrl || typeof fotoUrl !== 'string' || !fotoUrl.startsWith('/uploads/')) return;
  const safeBase = path.basename(fotoUrl.slice('/uploads/'.length));
  const filePath = path.resolve(config.uploadDir, safeBase);
  const uploadRoot = path.resolve(config.uploadDir);
  if (filePath.startsWith(uploadRoot + path.sep) && fs.existsSync(filePath)) {
    try {
      fs.unlinkSync(filePath);
    } catch {
      // Ignore cleanup errors
    }
  }
}

/**
 * Calculate Haversine distance in meters between two GPS coordinates.
 */
function haversineMeters(lat1, lon1, lat2, lon2) {
  const R = 6371000;
  const toRad = (deg) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(R * c * 100) / 100;
}

function maskNik(nik) {
  const str = String(nik || '').trim();
  if (str.length <= 6) return '*'.repeat(str.length);
  return `${str.slice(0, 4)}${'*'.repeat(Math.max(4, str.length - 6))}${str.slice(-2)}`;
}

function generateCode(db, table, column, prefix) {
  const year = new Date().getFullYear();
  const pattern = `${prefix}-${year}-%`;
  const rows = db
    .prepare(`SELECT ${column} AS kode FROM ${table} WHERE ${column} LIKE ?`)
    .all(pattern);
  let maxSeq = 0;
  for (const row of rows) {
    const match = String(row.kode).match(/-(\d+)$/);
    if (match) {
      const n = Number(match[1]);
      if (n > maxSeq) maxSeq = n;
    }
  }
  const next = String(maxSeq + 1).padStart(3, '0');
  return `${prefix}-${year}-${next}`;
}

function formatIndonesianDate(date = new Date()) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return `${date.getDate()} ${months[date.getMonth()]} ${date.getFullYear()}`;
}

module.exports = {
  setCorsHeaders,
  setSecurityAndCorsHeaders,
  checkRateLimit,
  resetRateLimiters,
  getClientIp,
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
};
