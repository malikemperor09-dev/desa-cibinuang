// ============================================================================
// SUPABASE EDGE FUNCTION `api` — ZERO-COST (Rp0/MONTH) PRODUCTION BACKEND
// Sistem Informasi dan Pelayanan Publik Terpadu Pemerintah Desa Cibinuang
// ============================================================================
// Menyediakan 100% kompatibilitas kontrak REST API dengan aplikasi Flutter Web
// & Android Desa Cibinuang di atas:
// - Supabase PostgreSQL Free Tier (500 MB, RLS ketat)
// - Supabase Storage Free Tier (1 GB: `cibinuang-public` & `cibinuang-private`)
// - Supabase Edge Functions Free Tier (500.000 invocations / bulan)
// Tanpa mengekspos `SUPABASE_SERVICE_ROLE_KEY` ke frontend!
// ============================================================================

import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const JWT_SECRET =
  Deno.env.get("APP_JWT_SECRET") ||
  Deno.env.get("JWT_SECRET") ||
  SUPABASE_SERVICE_ROLE_KEY;
const CORS_ORIGIN = Deno.env.get("CORS_ORIGIN") || "*";
const MAX_UPLOAD_BYTES = Number(Deno.env.get("MAX_UPLOAD_BYTES") || 5 * 1024 * 1024);

const OFFICE = {
  name: Deno.env.get("OFFICE_NAME") || "Balai Desa Cibinuang",
  lat: Number(Deno.env.get("OFFICE_LAT") || -6.9978426),
  lng: Number(Deno.env.get("OFFICE_LNG") || 108.4732955),
  radiusMeters: Number(Deno.env.get("OFFICE_RADIUS_METERS") || 100),
};

const PUBLIC_BUCKET = "cibinuang-public";
const PRIVATE_BUCKET = "cibinuang-private";

const VALID_SURAT_STATUS = ["Menunggu", "Proses", "Siap", "Selesai", "Ditolak"];
const VALID_PENGADUAN_STATUS = ["Menunggu", "Diproses", "Ditindaklanjuti", "Selesai", "Ditolak"];
const VALID_PEM_LEVEL = ["top", "mid", "sub"];
const VALID_KEHADIRAN_STATUS = [
  "Hadir",
  "Terlambat",
  "Izin",
  "Sakit",
  "Cuti",
  "Dinas Luar",
  "Libur",
  "Belum Hadir",
];

const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

// ==================== WIB TIME HELPERS (UTC+7) ====================

function wibDate(d = new Date()): Date {
  return new Date(d.getTime() + 7 * 3600 * 1000);
}

function nowWibIso(d = new Date()): string {
  const w = wibDate(d);
  const pad = (n: number) => String(n).padStart(2, "0");
  return (
    `${w.getUTCFullYear()}-${pad(w.getUTCMonth() + 1)}-${pad(w.getUTCDate())} ` +
    `${pad(w.getUTCHours())}:${pad(w.getUTCMinutes())}:${pad(w.getUTCSeconds())}`
  );
}

function todayWibYmd(d = new Date()): string {
  const w = wibDate(d);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${w.getUTCFullYear()}-${pad(w.getUTCMonth() + 1)}-${pad(w.getUTCDate())}`;
}

function formatIndonesianDate(isoOrDate?: string | Date): string {
  const months = [
    "Januari", "Februari", "Maret", "April", "Mei", "Juni",
    "Juli", "Agustus", "September", "Oktober", "November", "Desember",
  ];
  const d = typeof isoOrDate === "string"
    ? new Date(isoOrDate.includes("T") ? isoOrDate : isoOrDate.replace(" ", "T") + "+07:00")
    : (isoOrDate ?? new Date());
  if (Number.isNaN(d.getTime())) return String(isoOrDate ?? "");
  const w = wibDate(d);
  return `${w.getUTCDate()} ${months[w.getUTCMonth()]} ${w.getUTCFullYear()}`;
}

// ==================== SECURITY HEADERS & RATE LIMITER ====================

const rateBuckets = new Map<string, { count: number; resetAt: number }>();

function checkRateLimit(key: string, maxReq: number, windowMs: number) {
  const now = Date.now();
  let entry = rateBuckets.get(key);
  if (!entry || now >= entry.resetAt) {
    entry = { count: 0, resetAt: now + windowMs };
    rateBuckets.set(key, entry);
  }
  entry.count += 1;
  if (entry.count > maxReq) {
    return {
      allowed: false,
      retryAfterSec: Math.max(1, Math.ceil((entry.resetAt - now) / 1000)),
    };
  }
  return { allowed: true, retryAfterSec: 0 };
}

function getClientIp(req: Request): string {
  const xff = req.headers.get("x-forwarded-for");
  if (xff) return xff.split(",")[0].trim();
  return req.headers.get("cf-connecting-ip") || "unknown";
}

function buildHeaders(req: Request, extra: Record<string, string> = {}): Headers {
  const reqOrigin = req.headers.get("origin") || "";
  let allowOrigin = "*";
  if (CORS_ORIGIN !== "*") {
    const list = CORS_ORIGIN.split(",").map((s) => s.trim()).filter(Boolean);
    allowOrigin = reqOrigin && list.includes(reqOrigin) ? reqOrigin : (list[0] || "*");
  }
  const h = new Headers({
    "Access-Control-Allow-Origin": allowOrigin,
    "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization, apikey, x-client-info",
    "Access-Control-Max-Age": "86400",
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "strict-origin-when-cross-origin",
    ...extra,
  });
  if (CORS_ORIGIN !== "*") h.set("Vary", "Origin");
  return h;
}

function jsonRes(req: Request, status: number, payload: unknown): Response {
  if (status === 204) {
    return new Response(null, { status: 204, headers: buildHeaders(req) });
  }
  return new Response(JSON.stringify(payload), {
    status,
    headers: buildHeaders(req, { "Content-Type": "application/json; charset=utf-8" }),
  });
}

function errRes(req: Request, status: number, message: string, details?: unknown): Response {
  const body: Record<string, unknown> = { success: false, message };
  if (details !== undefined) body.details = details;
  return jsonRes(req, status, body);
}

// ==================== WEB CRYPTO: PBKDF2, HMAC-SHA256 JWT & QR ====================

const enc = new TextEncoder();

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes).map((b) => b.toString(16).padStart(2, "0")).join("");
}

function randomHex(byteLen: number): string {
  const arr = new Uint8Array(byteLen);
  crypto.getRandomValues(arr);
  return toHex(arr);
}

function generateSecurePin(digits = 6): string {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  const min = 10 ** (digits - 1);
  const range = 9 * min;
  return String(min + (arr[0] % range));
}

function generateSecureReferenceCode(prefix: string): string {
  const year = wibDate().getUTCFullYear();
  return `CBN-${prefix}-${year}-${randomHex(4).toUpperCase()}`;
}

function timingSafeEqualStr(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function hashPasswordPbkdf2(password: string): Promise<string> {
  const salt = randomHex(16);
  const iterations = 100000;
  const keyMat = await crypto.subtle.importKey("raw", enc.encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", salt: enc.encode(salt), iterations, hash: "SHA-256" },
    keyMat,
    256,
  );
  return `pbkdf2$${iterations}$${salt}$${toHex(new Uint8Array(bits))}`;
}

async function verifyPasswordPbkdf2(password: string, stored: string): Promise<boolean> {
  if (!stored || !stored.startsWith("pbkdf2$")) return false;
  const parts = stored.split("$");
  if (parts.length !== 4) return false;
  const iterations = Number(parts[1]);
  const salt = parts[2];
  const expectedHex = parts[3];
  const keyMat = await crypto.subtle.importKey("raw", enc.encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits(
    { name: "PBKDF2", salt: enc.encode(salt), iterations, hash: "SHA-256" },
    keyMat,
    256,
  );
  return timingSafeEqualStr(toHex(new Uint8Array(bits)), expectedHex);
}

function b64UrlEncodeBytes(bytes: Uint8Array): string {
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function b64UrlEncodeStr(str: string): string {
  return b64UrlEncodeBytes(enc.encode(str));
}

function b64UrlDecodeStr(b64url: string): string {
  const pad = (4 - (b64url.length % 4)) % 4;
  const b64 = b64url.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat(pad);
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

async function hmacSha256Bytes(secret: string, message: string): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(message));
  return new Uint8Array(sig);
}

async function signJwt(payload: Record<string, unknown>, expiresInSec = 86400): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = b64UrlEncodeStr(JSON.stringify({ alg: "HS256", typ: "JWT" }));
  const body = b64UrlEncodeStr(JSON.stringify({ ...payload, iat: now, exp: now + expiresInSec }));
  const data = `${header}.${body}`;
  const sig = b64UrlEncodeBytes(await hmacSha256Bytes(JWT_SECRET, data));
  return `${data}.${sig}`;
}

async function verifyJwt(token: string): Promise<Record<string, unknown> | null> {
  if (!token) return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [header, body, sig] = parts;
  const expected = b64UrlEncodeBytes(await hmacSha256Bytes(JWT_SECRET, `${header}.${body}`));
  if (!timingSafeEqualStr(sig, expected)) return null;
  try {
    const payload = JSON.parse(b64UrlDecodeStr(body));
    const now = Math.floor(Date.now() / 1000);
    if (payload.exp && Number(payload.exp) < now) return null;
    return payload;
  } catch {
    return null;
  }
}

async function extractUser(req: Request): Promise<Record<string, unknown> | null> {
  const auth = req.headers.get("authorization") || "";
  const m = auth.match(/^Bearer\s+(.+)$/i);
  if (!m) return null;
  return await verifyJwt(m[1].trim());
}

// ==================== QR ROTATING TOKEN ====================

async function buildRotatingQrToken(sessionRow: Record<string, unknown>, nowSec: number) {
  const rotSec = Math.max(15, Number(sessionRow.rotation_seconds || 60));
  const slot = Math.floor(nowSec / rotSec);
  const sigHex = toHex(
    await hmacSha256Bytes(String(sessionRow.session_secret), `${sessionRow.session_code}:${slot}`),
  ).slice(0, 32);
  const nextSlotAt = (slot + 1) * rotSec;
  return {
    qr_token: `CBNQR.${sessionRow.session_code}.${slot}.${sigHex}`,
    slot,
    rotates_in_seconds: Math.max(1, nextSlotAt - nowSec),
    rotation_seconds: rotSec,
  };
}

async function verifyRotatingQrToken(qrTokenRaw: string, sessionRow: Record<string, unknown>, nowSec: number) {
  const parts = qrTokenRaw.trim().split(".");
  if (parts.length !== 4 || parts[0] !== "CBNQR") return { valid: false, reason: "INVALID_FORMAT" };
  const [, code, slotStr, sigHex] = parts;
  if (code !== sessionRow.session_code || !/^\d+$/.test(slotStr) || !/^[0-9a-f]{32}$/i.test(sigHex)) {
    return { valid: false, reason: "INVALID_TOKEN" };
  }
  const slot = Number(slotStr);
  const rotSec = Math.max(15, Number(sessionRow.rotation_seconds || 60));
  const currentSlot = Math.floor(nowSec / rotSec);
  if (slot > currentSlot || currentSlot - slot > 1) {
    return { valid: false, reason: "SCREENSHOT_EXPIRED" };
  }
  const expected = toHex(
    await hmacSha256Bytes(String(sessionRow.session_secret), `${sessionRow.session_code}:${slot}`),
  ).slice(0, 32);
  if (!timingSafeEqualStr(sigHex.toLowerCase(), expected.toLowerCase())) {
    return { valid: false, reason: "INVALID_SIGNATURE" };
  }
  return { valid: true };
}

function computeLatenessMinutesWib(jamBatas: string, now = new Date()): number {
  if (!jamBatas || !/^\d{2}:\d{2}$/.test(jamBatas)) return 0;
  const [hh, mm] = jamBatas.split(":").map(Number);
  const w = wibDate(now);
  const nowMinutes = w.getUTCHours() * 60 + w.getUTCMinutes();
  const limitMinutes = hh * 60 + mm;
  return nowMinutes > limitMinutes ? nowMinutes - limitMinutes : 0;
}

// ==================== STORAGE & IMAGE VALIDATION ====================

function detectImageType(bytes: Uint8Array): { ext: string; mime: string } | null {
  if (!bytes || bytes.length < 12) return null;
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { ext: ".jpg", mime: "image/jpeg" };
  }
  if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
    return { ext: ".png", mime: "image/png" };
  }
  if (bytes[0] === 0x47 && bytes[1] === 0x49 && bytes[2] === 0x46) {
    return { ext: ".gif", mime: "image/gif" };
  }
  const riff = String.fromCharCode(bytes[0], bytes[1], bytes[2], bytes[3]);
  const webp = String.fromCharCode(bytes[8], bytes[9], bytes[10], bytes[11]);
  if (riff === "RIFF" && webp === "WEBP") {
    return { ext: ".webp", mime: "image/webp" };
  }
  return null;
}

function decodeBase64Image(input: string): Uint8Array {
  let cleaned = input.trim();
  const m = cleaned.match(/^data:([^;]+);base64,(.+)$/s);
  if (m) cleaned = m[2];
  const bin = atob(cleaned);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function uploadValidatedImage(
  base64OrBytes: string | Uint8Array | null,
  prefix: string,
  isPrivate: boolean,
): Promise<string | null> {
  if (!base64OrBytes) return null;
  const bytes = typeof base64OrBytes === "string" ? decodeBase64Image(base64OrBytes) : base64OrBytes;
  if (bytes.length === 0) return null;
  if (bytes.length > MAX_UPLOAD_BYTES) {
    throw { status: 413, message: "Ukuran gambar melebihi batas maksimal 5 MB." };
  }
  const detected = detectImageType(bytes);
  if (!detected) {
    throw { status: 400, message: "Format file harus berupa gambar valid (JPG, PNG, WEBP, atau GIF)." };
  }
  const filename = `${prefix}_${Date.now()}_${randomHex(6)}${detected.ext}`;
  const bucket = isPrivate ? PRIVATE_BUCKET : PUBLIC_BUCKET;
  const { error } = await supabase.storage.from(bucket).upload(filename, bytes, {
    contentType: detected.mime,
    upsert: false,
  });
  if (error) {
    throw { status: 500, message: `Gagal menyimpan gambar ke Storage: ${error.message}` };
  }
  if (!isPrivate) {
    const { data } = supabase.storage.from(PUBLIC_BUCKET).getPublicUrl(filename);
    return data.publicUrl;
  }
  return `/uploads/${filename}`;
}

function haversineMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return Math.round(R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)) * 100) / 100;
}

function parseJsonSafe<T>(raw: unknown, fallback: T): T {
  if (typeof raw !== "string") return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function escapeCsvCell(val: unknown): string {
  const s = String(val ?? "");
  if (s.includes(",") || s.includes('"') || s.includes("\n")) {
    return `"${s.replace(/"/g, '""')}"`;
  }
  return s;
}

async function parseBody(req: Request): Promise<Record<string, unknown>> {
  const ct = (req.headers.get("content-type") || "").toLowerCase();
  if (ct.includes("multipart/form-data")) {
    const fd = await req.formData();
    const out: Record<string, unknown> = {};
    for (const [k, v] of fd.entries()) {
      if (v instanceof File) {
        out[`_file_${k}`] = new Uint8Array(await v.arrayBuffer());
      } else {
        out[k] = String(v);
      }
    }
    return out;
  }
  const text = await req.text();
  if (!text.trim()) return {};
  try {
    return JSON.parse(text);
  } catch {
    throw { status: 400, message: "Format JSON tidak valid." };
  }
}

function normalizePath(urlPathname: string): string {
  // Supabase Edge runtime passes `/api/...` (function slug + subpath) OR `/functions/v1/api/...`
  let p = urlPathname;
  if (p.startsWith("/functions/v1/api")) {
    p = p.slice("/functions/v1/api".length);
  } else if (p === "/api") {
    p = "/";
  } else if (p.startsWith("/api/")) {
    p = p.slice("/api".length);
  }
  if (!p.startsWith("/")) p = "/" + p;
  p = p.replace(/\/+$/, "") || "/";
  return p;
}

// ==================== FORMATTERS ====================

function formatProfilRow(row: Record<string, unknown> | null) {
  if (!row) return null;
  return {
    ...row,
    batas_wilayah: {
      utara: row.batas_utara,
      selatan: row.batas_selatan,
      barat: row.batas_barat,
      timur: row.batas_timur,
    },
    koordinat: { latitude: row.latitude, longitude: row.longitude },
    statistik: parseJsonSafe(row.statistik_json, []),
  };
}

function formatLembagaRow(row: Record<string, unknown> | null) {
  if (!row) return null;
  return {
    id: row.id,
    nama: row.nama,
    pimpinan: row.pimpinan,
    deskripsi: row.deskripsi,
    pengurus: parseJsonSafe(row.pengurus_json, []),
    urutan: row.urutan,
    created_at: row.created_at,
  };
}

async function syncExpiredQrSessions(nowSec: number) {
  await supabase
    .from("qr_absensi_sessions")
    .update({
      is_active: 0,
      ended_at_epoch: nowSec,
      ended_at: nowWibIso(),
    })
    .eq("is_active", 1)
    .lte("expires_at_epoch", nowSec);
}

async function formatQrSessionPayload(sessionRow: Record<string, unknown>, nowSec: number) {
  const isExpired = nowSec >= Number(sessionRow.expires_at_epoch);
  const isActive = Number(sessionRow.is_active) === 1 && !isExpired;

  const { data: scans } = await supabase
    .from("absensi")
    .select("id, user_id, jenis, waktu_absen, status_kehadiran, terlambat_menit, users(full_name, jabatan, nipd)")
    .eq("qr_session_id", sessionRow.id)
    .order("id", { ascending: false });

  const attendees = (scans || []).map((a: Record<string, unknown>) => {
    const u = (a.users || {}) as Record<string, unknown>;
    return {
      id: a.id,
      user_id: a.user_id,
      jenis: a.jenis,
      waktu_absen: a.waktu_absen,
      status_kehadiran: a.status_kehadiran,
      terlambat_menit: a.terlambat_menit,
      full_name: u.full_name || "-",
      jabatan: u.jabatan || "-",
      nipd: u.nipd || "-",
    };
  });

  const { count: totalEligible } = await supabase
    .from("users")
    .select("id", { count: "exact", head: true })
    .eq("aktif", 1);

  const tokenInfo = isActive ? await buildRotatingQrToken(sessionRow, nowSec) : null;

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
    remaining_seconds: isActive ? Math.max(0, Number(sessionRow.expires_at_epoch) - nowSec) : 0,
    qr_token: tokenInfo ? tokenInfo.qr_token : null,
    rotates_in_seconds: tokenInfo ? tokenInfo.rotates_in_seconds : 0,
    rotation_seconds: sessionRow.rotation_seconds,
    hadir_count: attendees.length,
    total_perangkat_aktif: totalEligible || 0,
    attendees,
  };
}

// ==================== MAIN EDGE HANDLER ====================

Deno.serve(async (req: Request) => {
  try {
    if (req.method === "OPTIONS") {
      return jsonRes(req, 204, null);
    }

    const url = new URL(req.url);
    const pathname = normalizePath(url.pathname);
    const method = req.method.toUpperCase();

    // 1. Protected Private Uploads (Citizen Complaint Photos & Staff Selfies)
    if (method === "GET" && pathname.startsWith("/uploads/")) {
      const filename = decodeURIComponent(pathname.slice("/uploads/".length));
      const isPrivate = filename.startsWith("pengaduan_") || filename.startsWith("absensi_");
      if (isPrivate) {
        const bearerUser = await extractUser(req);
        const qToken = (url.searchParams.get("token") || "").trim();
        const tokenUser = bearerUser || (qToken ? await verifyJwt(qToken) : null);
        if (!tokenUser) {
          return errRes(req, 403, "Dokumen/foto bersifat privat dan hanya dapat diakses oleh petugas berwenang.");
        }
        const { data, error } = await supabase.storage.from(PRIVATE_BUCKET).download(filename);
        if (error || !data) return errRes(req, 404, "File privat tidak ditemukan.");
        return new Response(data, {
          status: 200,
          headers: buildHeaders(req, {
            "Content-Type": data.type || "image/jpeg",
            "Cache-Control": "private, max-age=300",
          }),
        });
      }
      const { data } = supabase.storage.from(PUBLIC_BUCKET).getPublicUrl(filename);
      return Response.redirect(data.publicUrl, 302);
    }

    // 2. Health & App Release Metadata
    if (method === "GET" && (pathname === "/api/health" || pathname === "/")) {
      return jsonRes(req, 200, {
        success: true,
        service: "Desa Cibinuang API (Supabase Edge + PostgreSQL)",
        status: "ok",
        timestamp: new Date().toISOString(),
      });
    }

    if (method === "GET" && pathname === "/api/app-release") {
      const apkUrl =
        Deno.env.get("ANDROID_APK_URL") ||
        "https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk";
      return jsonRes(req, 200, {
        success: true,
        data: {
          available: Boolean(apkUrl),
          version: Deno.env.get("ANDROID_APK_VERSION") || "1.0.0 (Build 1)",
          size_label: Deno.env.get("ANDROID_APK_SIZE") || "APK Release",
          download_url: apkUrl || null,
        },
      });
    }

    // 3. Public Info Desa
    if (method === "GET" && pathname === "/api/profil") {
      const { data } = await supabase.from("profil_desa").select("*").eq("id", 1).maybeSingle();
      return jsonRes(req, 200, { success: true, data: formatProfilRow(data) });
    }

    if (method === "GET" && pathname === "/api/pemerintahan") {
      const user = await extractUser(req);
      const includeInactive = url.searchParams.get("all") === "1" && Boolean(user);
      const q = (url.searchParams.get("q") || "").trim();
      const level = (url.searchParams.get("level") || "").trim();

      let query = supabase.from("pemerintahan").select("*").order("urutan", { ascending: true }).order("id", { ascending: true });
      if (!includeInactive) query = query.eq("aktif", 1);
      if (VALID_PEM_LEVEL.includes(level)) query = query.eq("level", level);
      if (q) query = query.or(`nama.ilike.%${q}%,jabatan.ilike.%${q}%,deskripsi.ilike.%${q}%`);

      const { data } = await query;
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    if (method === "GET" && pathname === "/api/lembaga") {
      const { data } = await supabase.from("lembaga").select("*").order("urutan", { ascending: true }).order("id", { ascending: true });
      return jsonRes(req, 200, { success: true, data: (data || []).map(formatLembagaRow) });
    }

    const lembagaDetailMatch = pathname.match(/^\/api\/lembaga\/(\d+)$/);
    if (method === "GET" && lembagaDetailMatch) {
      const { data } = await supabase.from("lembaga").select("*").eq("id", Number(lembagaDetailMatch[1])).maybeSingle();
      if (!data) return errRes(req, 404, "Lembaga desa tidak ditemukan.");
      return jsonRes(req, 200, { success: true, data: formatLembagaRow(data) });
    }

    const beritaDetailMatch = pathname.match(/^\/api\/berita\/(\d+)$/);
    if (method === "GET" && beritaDetailMatch) {
      const { data } = await supabase.from("berita").select("*").eq("id", Number(beritaDetailMatch[1])).maybeSingle();
      if (!data) return errRes(req, 404, "Berita tidak ditemukan.");
      return jsonRes(req, 200, { success: true, data });
    }

    if (method === "GET" && pathname === "/api/berita") {
      const user = await extractUser(req);
      const showAll = url.searchParams.get("all") === "1" && Boolean(user);
      const q = (url.searchParams.get("q") || "").trim();
      const limit = Number(url.searchParams.get("limit") || 0);

      let query = supabase.from("berita").select("*").order("id", { ascending: false });
      if (!showAll) query = query.eq("is_published", 1);
      if (q) query = query.or(`judul.ilike.%${q}%,snippet.ilike.%${q}%,isi_lengkap.ilike.%${q}%`);
      if (limit > 0) query = query.limit(Math.min(limit, 100));

      const { data } = await query;
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    if (method === "GET" && pathname === "/api/agenda") {
      const { data } = await supabase.from("agenda").select("*").order("id", { ascending: false });
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    if (method === "GET" && pathname === "/api/jenis-surat") {
      const { data } = await supabase.from("jenis_surat").select("*").eq("aktif", 1).order("id", { ascending: true });
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    if (method === "GET" && pathname === "/api/umkm") {
      const user = await extractUser(req);
      const includeInactive = url.searchParams.get("all") === "1" && Boolean(user);
      const q = (url.searchParams.get("q") || "").trim();

      let query = supabase.from("umkm").select("*").order("urutan", { ascending: true }).order("id", { ascending: true });
      if (!includeInactive) query = query.eq("aktif", 1);
      if (q) query = query.or(`nama.ilike.%${q}%,kategori.ilike.%${q}%,pelaku_usaha.ilike.%${q}%`);

      const { data } = await query;
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    if (method === "GET" && pathname === "/api/galeri") {
      const user = await extractUser(req);
      const includeInactive = url.searchParams.get("all") === "1" && Boolean(user);
      const kategori = (url.searchParams.get("kategori") || "").trim();
      const penempatan = (url.searchParams.get("penempatan") || "").trim();
      const q = (url.searchParams.get("q") || "").trim();

      let query = supabase
        .from("galeri_foto")
        .select("*")
        .order("is_featured", { ascending: false })
        .order("urutan", { ascending: true })
        .order("id", { ascending: false });
      if (!includeInactive) query = query.eq("aktif", 1);
      if (kategori && kategori !== "semua") query = query.eq("kategori", kategori);
      if (penempatan && penempatan !== "semua") query = query.eq("penempatan", penempatan);
      if (q) query = query.or(`judul.ilike.%${q}%,deskripsi.ilike.%${q}%,kategori.ilike.%${q}%`);

      const { data } = await query;
      return jsonRes(req, 200, { success: true, data: data || [] });
    }

    // 4. Privacy-by-Design Citizen Tracking (`/api/lacak`)
    if (method === "POST" && pathname === "/api/lacak") {
      const rl = checkRateLimit(`lacak:${getClientIp(req)}`, 20, 15 * 60 * 1000);
      if (!rl.allowed) return errRes(req, 429, `Terlalu banyak percobaan pelacakan. Coba lagi dalam ${rl.retryAfterSec} detik.`);

      const fields = await parseBody(req);
      const kode = String(fields.kode_referensi || fields.kode || "").trim().toUpperCase();
      const verifikasi = String(fields.verifikasi || fields.pin || "").trim().replace(/\s+/g, "");
      if (!kode || !verifikasi) {
        return errRes(req, 400, "Kode referensi dan PIN pelacakan (atau 4 digit terakhir NIK/No. WA) wajib diisi.");
      }
      if (/^\d+$/.test(kode)) {
        return errRes(req, 404, "Kode referensi tidak ditemukan.");
      }

      const { data: suratRow } = await supabase.from("pengajuan_surat").select("*").ilike("kode_surat", kode).maybeSingle();
      if (suratRow) {
        const pinOk = suratRow.pin_lacak && verifikasi === String(suratRow.pin_lacak);
        const nikOk = verifikasi.length >= 4 && String(suratRow.nik || "").endsWith(verifikasi);
        const waDigits = String(suratRow.no_wa || "").replace(/\D/g, "");
        const waOk = verifikasi.length >= 4 && waDigits.length >= 4 && waDigits.endsWith(verifikasi.replace(/\D/g, ""));
        if (!pinOk && !nikOk && !waOk) {
          return errRes(req, 403, "Verifikasi kepemilikan tidak cocok.");
        }
        return jsonRes(req, 200, {
          success: true,
          data: {
            jenis_dokumen: "PENGAJUAN_SURAT",
            kode_referensi: suratRow.kode_surat,
            kategori_layanan: suratRow.jenis_surat,
            tanggal_pengajuan: formatIndonesianDate(String(suratRow.created_at)),
            created_at: suratRow.created_at,
            updated_at: suratRow.updated_at,
            status: suratRow.status,
            tanggapan_resmi: suratRow.catatan_admin || "",
            riwayat: parseJsonSafe(suratRow.riwayat_json, []),
          },
        });
      }

      const { data: aduRow } = await supabase.from("pengaduan").select("*").ilike("kode_laporan", kode).maybeSingle();
      if (aduRow) {
        const pinOk = aduRow.pin_lacak && verifikasi === String(aduRow.pin_lacak);
        const waDigits = String(aduRow.no_wa || "").replace(/\D/g, "");
        const waOk = verifikasi.length >= 4 && waDigits.length >= 4 && waDigits.endsWith(verifikasi.replace(/\D/g, ""));
        if (!pinOk && !waOk) {
          return errRes(req, 403, "Verifikasi kepemilikan tidak cocok.");
        }
        return jsonRes(req, 200, {
          success: true,
          data: {
            jenis_dokumen: "PENGADUAN_WARGA",
            kode_referensi: aduRow.kode_laporan,
            kategori_layanan: aduRow.kategori,
            ringkasan_laporan: aduRow.pesan,
            tanggal_pengajuan: formatIndonesianDate(String(aduRow.created_at)),
            created_at: aduRow.created_at,
            updated_at: aduRow.updated_at,
            status: aduRow.status,
            tanggapan_resmi: aduRow.tanggapan_admin || "",
            riwayat: parseJsonSafe(aduRow.riwayat_json, []),
          },
        });
      }

      return errRes(req, 404, "Laporan atau permohonan dengan kode referensi tersebut tidak ditemukan.");
    }

    // 5. Pengajuan Surat & Pengaduan Warga
    if (pathname === "/api/surat" && method === "POST") {
      const rl = checkRateLimit(`surat:${getClientIp(req)}`, 12, 15 * 60 * 1000);
      if (!rl.allowed) return errRes(req, 429, `Batas pengiriman tercapai. Tunggu ${rl.retryAfterSec} detik.`);

      const fields = await parseBody(req);
      const jenisSurat = String(fields.jenis_surat || "").trim();
      const namaLengkap = String(fields.nama_lengkap || "").trim();
      const nik = String(fields.nik || "").replace(/\s+/g, "");
      const noWa = String(fields.no_wa || "").trim();
      const keperluan = String(fields.keperluan || "").trim();

      if (!jenisSurat || !namaLengkap || !nik || !noWa || !keperluan) {
        return errRes(req, 400, "Semua field wajib diisi.");
      }
      if (!/^\d{16}$/.test(nik)) {
        return errRes(req, 400, "NIK harus berupa 16 digit angka.");
      }

      const kodeSurat = generateSecureReferenceCode("SRT");
      const pinLacak = generateSecurePin(6);
      const waktu = nowWibIso();
      const history = JSON.stringify([{ status: "Proses", waktu, keterangan: "Permohonan surat berhasil dikirim oleh pemohon." }]);

      const { data: created, error } = await supabase
        .from("pengajuan_surat")
        .insert({
          kode_surat: kodeSurat,
          jenis_surat: jenisSurat,
          nama_lengkap: namaLengkap,
          nik,
          no_wa: noWa,
          keperluan,
          status: "Proses",
          pin_lacak: pinLacak,
          riwayat_json: history,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);

      return jsonRes(req, 201, {
        success: true,
        message: `Permohonan ${jenisSurat} berhasil dikirim.`,
        data: {
          kode_surat: created.kode_surat,
          kode_referensi: created.kode_surat,
          pin_lacak: pinLacak,
          jenis_surat: created.jenis_surat,
          status: created.status,
          tanggal_label: formatIndonesianDate(String(created.created_at)),
        },
      });
    }

    if (pathname === "/api/pengaduan" && method === "POST") {
      const rl = checkRateLimit(`adu:${getClientIp(req)}`, 12, 15 * 60 * 1000);
      if (!rl.allowed) return errRes(req, 429, `Batas pengiriman tercapai. Tunggu ${rl.retryAfterSec} detik.`);

      const fields = await parseBody(req);
      const kategori = String(fields.kategori || "").trim();
      const pesan = String(fields.pesan || "").trim();
      const namaPelapor = String(fields.nama_pelapor || "Warga Desa Cibinuang").trim();
      const noWa = fields.no_wa ? String(fields.no_wa).trim() : null;
      if (!kategori || !pesan) return errRes(req, 400, "Kategori dan isi laporan pengaduan wajib diisi.");

      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const fotoUrl = await uploadValidatedImage(rawFoto, "pengaduan", true);

      const kodeLaporan = generateSecureReferenceCode("ADU");
      const pinLacak = generateSecurePin(6);
      const waktu = nowWibIso();
      const history = JSON.stringify([{ status: "Diproses", waktu, keterangan: "Laporan masyarakat diterima dan menunggu verifikasi petugas desa." }]);

      const { data: created, error } = await supabase
        .from("pengaduan")
        .insert({
          kode_laporan: kodeLaporan,
          kategori,
          pesan,
          nama_pelapor: namaPelapor,
          no_wa: noWa,
          foto_url: fotoUrl,
          status: "Diproses",
          pin_lacak: pinLacak,
          riwayat_json: history,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);

      return jsonRes(req, 201, {
        success: true,
        message: "Pengaduan berhasil dikirim.",
        data: {
          kode_laporan: created.kode_laporan,
          kode_referensi: created.kode_laporan,
          pin_lacak: pinLacak,
          kategori: created.kategori,
          status: created.status,
          tanggal_label: formatIndonesianDate(String(created.created_at)),
        },
      });
    }

    // 6. Authentication
    if (method === "POST" && pathname === "/api/auth/login") {
      const rl = checkRateLimit(`login:${getClientIp(req)}`, 10, 15 * 60 * 1000);
      if (!rl.allowed) return errRes(req, 429, `Terlalu banyak percobaan login. Tunggu ${rl.retryAfterSec} detik.`);

      const fields = await parseBody(req);
      const username = String(fields.username || "").trim();
      const password = String(fields.password || "");
      if (!username || !password) return errRes(req, 400, "Username/NIPD dan password wajib diisi.");

      const { data: user } = await supabase
        .from("users")
        .select("*")
        .or(`username.eq.${username},nipd.eq.${username}`)
        .eq("aktif", 1)
        .maybeSingle();

      if (!user || !(await verifyPasswordPbkdf2(password, String(user.password_hash)))) {
        return errRes(req, 401, "Username atau Password salah.");
      }

      const token = await signJwt({
        sub: user.id,
        username: user.username,
        full_name: user.full_name,
        jabatan: user.jabatan,
        role: user.role,
      });

      return jsonRes(req, 200, {
        success: true,
        message: "Login berhasil.",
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
          office: OFFICE,
        },
      });
    }

    // ==================== AUTHENTICATED ROUTES BELOW ====================
    const authUser = await extractUser(req);
    if (!authUser) {
      return errRes(req, 401, "Silakan login terlebih dahulu (token tidak valid atau kedaluwarsa).");
    }
    const isAdmin = authUser.role === "admin";

    if (method === "GET" && pathname === "/api/auth/me") {
      const { data: user } = await supabase
        .from("users")
        .select("id, username, nipd, full_name, jabatan, role, aktif, created_at")
        .eq("id", authUser.sub)
        .maybeSingle();
      if (!user) return errRes(req, 404, "User tidak ditemukan.");
      return jsonRes(req, 200, { success: true, data: { user, office: OFFICE } });
    }

    if (method === "POST" && pathname === "/api/auth/change-password") {
      const fields = await parseBody(req);
      const oldPw = String(fields.old_password || "");
      const newPw = String(fields.new_password || "");
      if (!oldPw || !newPw) return errRes(req, 400, "Kata sandi lama dan baru wajib diisi.");
      if (newPw.length < 8) return errRes(req, 400, "Kata sandi baru minimal 8 karakter.");

      const { data: dbUser } = await supabase.from("users").select("*").eq("id", authUser.sub).maybeSingle();
      if (!dbUser || !(await verifyPasswordPbkdf2(oldPw, String(dbUser.password_hash)))) {
        return errRes(req, 401, "Kata sandi lama tidak sesuai.");
      }
      const nextHash = await hashPasswordPbkdf2(newPw);
      await supabase.from("users").update({ password_hash: nextHash, updated_at: new Date().toISOString() }).eq("id", dbUser.id);
      return jsonRes(req, 200, { success: true, message: "Kata sandi akun berhasil diperbarui." });
    }

    if (method === "GET" && pathname === "/api/surat") {
      const { data } = await supabase.from("pengajuan_surat").select("*").order("id", { ascending: false });
      const rows = (data || []).map((r: Record<string, unknown>) => ({
        ...r,
        riwayat: parseJsonSafe(r.riwayat_json, []),
        tanggal_label: formatIndonesianDate(String(r.created_at)),
      }));
      return jsonRes(req, 200, { success: true, data: rows });
    }

    if (method === "GET" && pathname === "/api/pengaduan") {
      const { data } = await supabase.from("pengaduan").select("*").order("id", { ascending: false });
      const rows = (data || []).map((r: Record<string, unknown>) => ({
        ...r,
        riwayat: parseJsonSafe(r.riwayat_json, []),
        tanggal_label: formatIndonesianDate(String(r.created_at)),
      }));
      return jsonRes(req, 200, { success: true, data: rows });
    }

    // QR Absensi Admin & Staff Scan
    if (method === "GET" && pathname === "/api/admin/qr-absensi/active") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const nowSec = Math.floor(Date.now() / 1000);
      await syncExpiredQrSessions(nowSec);

      const { data: activeRow } = await supabase
        .from("qr_absensi_sessions")
        .select("*")
        .eq("is_active", 1)
        .gt("expires_at_epoch", nowSec)
        .order("id", { ascending: false })
        .limit(1)
        .maybeSingle();

      const { data: recents } = await supabase
        .from("qr_absensi_sessions")
        .select("*")
        .order("id", { ascending: false })
        .limit(8);

      const formattedRecents = [];
      for (const s of recents || []) {
        formattedRecents.push(await formatQrSessionPayload(s, nowSec));
      }

      return jsonRes(req, 200, {
        success: true,
        data: {
          active_session: activeRow ? await formatQrSessionPayload(activeRow, nowSec) : null,
          recent_sessions: formattedRecents,
          server_now_epoch: nowSec,
        },
      });
    }

    if (method === "POST" && pathname === "/api/admin/qr-absensi/sessions") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const durasi = fields.durasi_jam !== undefined ? Number(fields.durasi_jam) : 8;
      if (!Number.isInteger(durasi) || durasi < 8 || durasi > 12) {
        return errRes(req, 400, "Durasi masa aktif QR harus antara 8 sampai 12 jam.");
      }
      const jenis = String(fields.jenis || "MASUK").trim().toUpperCase();
      if (!["MASUK", "PULANG"].includes(jenis)) return errRes(req, 400, "Jenis sesi harus MASUK atau PULANG.");

      const judulSesi = String(fields.judul_sesi || `Presensi ${jenis} Perangkat Desa`).trim();
      const jamBatas = fields.jam_batas_tepat && /^\d{2}:\d{2}$/.test(String(fields.jam_batas_tepat).trim())
        ? String(fields.jam_batas_tepat).trim()
        : (jenis === "MASUK" ? "08:00" : "15:30");

      const now = new Date();
      const nowSec = Math.floor(now.getTime() / 1000);
      const expiresSec = nowSec + durasi * 3600;
      const tanggal = todayWibYmd(now);
      const waktuStr = nowWibIso(now);

      await supabase.from("qr_absensi_sessions").update({ is_active: 0, ended_at_epoch: nowSec, ended_at: waktuStr }).eq("is_active", 1);

      const sessionCode = `SES-${tanggal.replace(/-/g, "")}-${randomHex(4).toUpperCase()}`;
      const sessionSecret = randomHex(32);

      const { data: created, error } = await supabase
        .from("qr_absensi_sessions")
        .insert({
          session_code: sessionCode,
          session_secret: sessionSecret,
          judul_sesi: judulSesi,
          jenis,
          tanggal,
          jam_batas_tepat: jamBatas,
          durasi_jam: durasi,
          rotation_seconds: 60,
          created_by: authUser.sub,
          starts_at_epoch: nowSec,
          expires_at_epoch: expiresSec,
          is_active: 1,
          created_at: waktuStr,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);

      return jsonRes(req, 201, {
        success: true,
        message: `Sesi QR Absensi (${durasi} jam) berhasil diaktifkan.`,
        data: await formatQrSessionPayload(created, nowSec),
      });
    }

    const endQrMatch = pathname.match(/^\/api\/admin\/qr-absensi\/sessions\/(\d+)\/end$/);
    if (method === "POST" && endQrMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const id = Number(endQrMatch[1]);
      const nowSec = Math.floor(Date.now() / 1000);
      const { data: updated } = await supabase
        .from("qr_absensi_sessions")
        .update({ is_active: 0, ended_at_epoch: nowSec, ended_at: nowWibIso() })
        .eq("id", id)
        .select("*")
        .maybeSingle();
      if (!updated) return errRes(req, 404, "Sesi QR tidak ditemukan.");
      return jsonRes(req, 200, {
        success: true,
        message: "Sesi QR Absensi telah diakhiri secara manual.",
        data: await formatQrSessionPayload(updated, nowSec),
      });
    }

    if (method === "POST" && pathname === "/api/absensi/scan-qr") {
      const { data: dbUser } = await supabase.from("users").select("*").eq("id", authUser.sub).maybeSingle();
      if (!dbUser || Number(dbUser.aktif) !== 1) {
        return errRes(req, 403, "Akun tidak memiliki izin presensi.", { code: "NO_PERMISSION" });
      }

      const fields = await parseBody(req);
      const qrToken = String(fields.qr_token || "").trim();
      const catatan = fields.catatan ? String(fields.catatan).trim() : null;

      // ==================== NEW: PERMANENT UNIQUE STAFF QR + 12-HOUR WORK SESSION ====================
      if (qrToken.startsWith("CBNSTF.")) {
        const now = new Date();
        const nowSec = Math.floor(now.getTime() / 1000);

        // Expire any past 12-hour work sessions automatically on server time
        await supabase
          .from("absensi_sesi_kerja")
          .update({ is_active: 0, ended_at_epoch: nowSec })
          .eq("is_active", 1)
          .lte("expires_at_epoch", nowSec);

        const { data: qrRow } = await supabase
          .from("perangkat_qr_codes")
          .select("*")
          .eq("qr_token", qrToken)
          .maybeSingle();

        if (!qrRow) {
          return errRes(req, 400, "QR Code tidak terdaftar atau sudah diganti dengan QR baru.", { code: "INVALID_QR" });
        }

        // Strict identity verification: QR A cannot be scanned by User B!
        if (Number(qrRow.user_id) !== Number(dbUser.id)) {
          return errRes(
            req,
            403,
            `Akses ditolak! QR Code ini terdaftar atas nama "${qrRow.label_nama}" dan tidak dapat digunakan oleh akun "${dbUser.full_name}". Gunakan QR milik Anda sendiri.`,
            { code: "QR_OWNER_MISMATCH" },
          );
        }

        if (Number(qrRow.is_active) !== 1) {
          return errRes(
            req,
            403,
            "QR Code Anda sedang berstatus nonaktif. Hubungi Administrator Desa untuk mengaktifkan kembali.",
            { code: "QR_DISABLED" },
          );
        }

        // Check active 12-hour work session for this official
        const { data: activeSes } = await supabase
          .from("absensi_sesi_kerja")
          .select("*")
          .eq("user_id", dbUser.id)
          .eq("is_active", 1)
          .gt("expires_at_epoch", nowSec)
          .order("id", { ascending: false })
          .limit(1)
          .maybeSingle();

        if (activeSes) {
          const remSec = Number(activeSes.expires_at_epoch) - nowSec;
          const remH = Math.floor(remSec / 3600);
          const remM = Math.ceil((remSec % 3600) / 60);
          return errRes(
            req,
            409,
            `Sesi kerja Anda masih aktif (mulai ${activeSes.waktu_mulai}, berakhir ${activeSes.waktu_berakhir} — sisa ${remH} jam ${remM} menit). QR tetap sama dan dapat dipindai kembali setelah sesi berakhir.`,
            {
              code: "ALREADY_ATTENDED",
              session_uid: activeSes.session_uid,
              waktu_mulai: activeSes.waktu_mulai,
              waktu_berakhir: activeSes.waktu_berakhir,
              remaining_seconds: remSec,
            },
          );
        }

        const { data: cfg } = await supabase.from("pengaturan_absensi").select("*").eq("id", 1).maybeSingle();
        const durasiJam = Number(cfg?.durasi_sesi_jam || 12);
        const rawLate = computeLatenessMinutesWib(String(cfg?.jam_masuk_baku || "08:00"), now);
        const terlambat = rawLate > Number(cfg?.toleransi_menit ?? 15) ? rawLate : 0;
        const statusKehadiran = terlambat > 0 ? "Terlambat" : "Hadir";

        const tanggalMulai = todayWibYmd(now);
        const waktuMulai = nowWibIso(now);
        const waktuBerakhir = nowWibIso(new Date(now.getTime() + durasiJam * 3600 * 1000));
        const expiresSec = nowSec + durasiJam * 3600;
        const sessionUid = `WRK-${tanggalMulai.replace(/-/g, "")}-${randomHex(4).toUpperCase()}`;

        const { data: absRow, error: absErr } = await supabase
          .from("absensi")
          .insert({
            user_id: dbUser.id,
            jenis: "MASUK",
            latitude: OFFICE.lat,
            longitude: OFFICE.lng,
            jarak_meter: 0,
            lokasi_valid: 1,
            catatan,
            metode: "QR_PERMANEN",
            perangkat_qr_id: qrRow.id,
            tanggal: tanggalMulai,
            status_kehadiran: statusKehadiran,
            terlambat_menit: terlambat,
            waktu_absen: waktuMulai,
          })
          .select("*")
          .single();
        if (absErr) return errRes(req, 500, absErr.message);

        const { data: sesRow, error: sesErr } = await supabase
          .from("absensi_sesi_kerja")
          .insert({
            session_uid: sessionUid,
            user_id: dbUser.id,
            qr_id: qrRow.id,
            absensi_id: absRow.id,
            tanggal_mulai: tanggalMulai,
            waktu_mulai: waktuMulai,
            waktu_berakhir: waktuBerakhir,
            starts_at_epoch: nowSec,
            expires_at_epoch: expiresSec,
            durasi_jam: durasiJam,
            status_kehadiran: statusKehadiran,
            terlambat_menit: terlambat,
            is_active: 1,
          })
          .select("*")
          .single();
        if (sesErr) return errRes(req, 500, sesErr.message);

        await supabase.from("absensi").update({ work_session_id: sesRow.id }).eq("id", absRow.id);

        await supabase.from("absensi_status_harian").upsert({
          user_id: dbUser.id,
          tanggal: tanggalMulai,
          status: statusKehadiran,
          keterangan: `Sesi Kerja ${durasiJam} Jam (${sessionUid})`,
          updated_by: dbUser.id,
          updated_at: waktuMulai,
        }, { onConflict: "user_id,tanggal" });

        return jsonRes(req, 201, {
          success: true,
          message: `Presensi QR berhasil! Sesi kerja aktif selama ${durasiJam} jam.`,
          data: {
            ...absRow,
            code: "SUCCESS",
            session_uid: sessionUid,
            judul_sesi: `Sesi Kerja ${durasiJam} Jam (${sessionUid})`,
            full_name: dbUser.full_name,
            jabatan: dbUser.jabatan,
            nipd: dbUser.nipd,
            waktu_mulai: waktuMulai,
            waktu_berakhir: waktuBerakhir,
            durasi_jam: durasiJam,
            starts_at_epoch: nowSec,
            expires_at_epoch: expiresSec,
          },
        });
      }

      const parts = qrToken.split(".");
      if (parts.length !== 4 || parts[0] !== "CBNQR") {
        return errRes(req, 400, "QR Code tidak valid.", { code: "INVALID_QR" });
      }

      const now = new Date();
      const nowSec = Math.floor(now.getTime() / 1000);
      await syncExpiredQrSessions(nowSec);

      const { data: sessionRow } = await supabase
        .from("qr_absensi_sessions")
        .select("*")
        .eq("session_code", parts[1])
        .maybeSingle();
      if (!sessionRow) return errRes(req, 400, "QR Code tidak terdaftar.", { code: "INVALID_QR" });
      if (nowSec < Number(sessionRow.starts_at_epoch)) {
        return errRes(req, 400, "Sesi absensi belum aktif.", { code: "SESSION_NOT_ACTIVE" });
      }
      if (Number(sessionRow.is_active) !== 1 || nowSec >= Number(sessionRow.expires_at_epoch)) {
        return errRes(req, 410, "QR Code sudah kedaluwarsa atau sesi telah diakhiri.", { code: "QR_EXPIRED" });
      }

      const ver = await verifyRotatingQrToken(qrToken, sessionRow, nowSec);
      if (!ver.valid) {
        const isOld = ver.reason === "SCREENSHOT_EXPIRED";
        return errRes(
          req,
          isOld ? 410 : 400,
          isOld ? "Token QR telah berputar/kedaluwarsa. Pindai QR terbaru di layar Admin." : "Tanda tangan QR tidak valid.",
          { code: isOld ? "QR_EXPIRED" : "INVALID_QR" },
        );
      }

      const { data: dup } = await supabase
        .from("absensi")
        .select("id, waktu_absen")
        .eq("qr_session_id", sessionRow.id)
        .eq("user_id", dbUser.id)
        .maybeSingle();
      if (dup) {
        return errRes(req, 409, `Anda sudah melakukan absensi pada sesi ini (${dup.waktu_absen}).`, {
          code: "ALREADY_ATTENDED",
          waktu_absen: dup.waktu_absen,
        });
      }

      const terlambat = sessionRow.jenis === "MASUK" ? computeLatenessMinutesWib(String(sessionRow.jam_batas_tepat), now) : 0;
      const statusKehadiran = terlambat > 0 ? "Terlambat" : "Hadir";
      const waktuServer = nowWibIso(now);

      const { data: created, error } = await supabase
        .from("absensi")
        .insert({
          user_id: dbUser.id,
          jenis: sessionRow.jenis,
          latitude: OFFICE.lat,
          longitude: OFFICE.lng,
          jarak_meter: 0,
          lokasi_valid: 1,
          catatan,
          metode: "QR",
          qr_session_id: sessionRow.id,
          tanggal: sessionRow.tanggal,
          status_kehadiran: statusKehadiran,
          terlambat_menit: terlambat,
          waktu_absen: waktuServer,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);

      if (sessionRow.jenis === "MASUK") {
        await supabase.from("absensi_status_harian").upsert({
          user_id: dbUser.id,
          tanggal: sessionRow.tanggal,
          status: statusKehadiran,
          keterangan: terlambat > 0 ? `Terlambat ${terlambat} menit (Scan QR)` : "Hadir tepat waktu (Scan QR)",
          updated_by: dbUser.id,
          updated_at: waktuServer,
        }, { onConflict: "user_id,tanggal" });
      }

      return jsonRes(req, 201, {
        success: true,
        message: `Presensi QR ${sessionRow.jenis} berhasil dicatat (${statusKehadiran}).`,
        data: {
          ...created,
          full_name: dbUser.full_name,
          jabatan: dbUser.jabatan,
          nipd: dbUser.nipd,
          code: "SUCCESS",
          judul_sesi: sessionRow.judul_sesi,
        },
      });
    }

    // GPS Verify & Submit Absensi
    if (method === "POST" && pathname === "/api/absensi/verify-location") {
      const fields = await parseBody(req);
      const lat = Number(fields.latitude);
      const lng = Number(fields.longitude);
      if (!Number.isFinite(lat) || !Number.isFinite(lng)) return errRes(req, 400, "Koordinat GPS tidak valid.");
      const jarak = haversineMeters(lat, lng, OFFICE.lat, OFFICE.lng);
      const valid = jarak <= OFFICE.radiusMeters;
      return jsonRes(req, 200, {
        success: true,
        data: {
          lokasi_valid: valid,
          jarak_meter: jarak,
          radius_meter: OFFICE.radiusMeters,
          kantor: OFFICE,
          pesan: valid
            ? `Lokasi Terverifikasi! Anda berada di area ${OFFICE.name} (Jarak ${jarak}m, maks ${OFFICE.radiusMeters}m).`
            : `Di luar radius kantor desa. Jarak Anda ${jarak}m dari ${OFFICE.name} (maks ${OFFICE.radiusMeters}m).`,
        },
      });
    }

    if (method === "POST" && pathname === "/api/absensi") {
      const fields = await parseBody(req);
      const jenis = String(fields.jenis || "").trim().toUpperCase();
      const lat = Number(fields.latitude);
      const lng = Number(fields.longitude);
      if (!["MASUK", "PULANG"].includes(jenis)) return errRes(req, 400, "Jenis absensi harus MASUK atau PULANG.");
      if (!Number.isFinite(lat) || !Number.isFinite(lng)) return errRes(req, 400, "Koordinat GPS wajib dikirim.");

      const jarak = haversineMeters(lat, lng, OFFICE.lat, OFFICE.lng);
      if (jarak > OFFICE.radiusMeters) {
        return errRes(req, 400, `Absensi ditolak: jarak ${jarak}m dari ${OFFICE.name} (maks ${OFFICE.radiusMeters}m).`);
      }

      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const fotoUrl = await uploadValidatedImage(rawFoto, "absensi", true);
      if (!fotoUrl) return errRes(req, 400, "Foto selfie bukti kehadiran wajib dilampirkan.");

      const now = new Date();
      const tanggal = todayWibYmd(now);
      const waktuServer = nowWibIso(now);
      const terlambat = jenis === "MASUK" ? computeLatenessMinutesWib("08:00", now) : 0;
      const statusKehadiran = terlambat > 0 ? "Terlambat" : "Hadir";

      const { data: created, error } = await supabase
        .from("absensi")
        .insert({
          user_id: authUser.sub,
          jenis,
          latitude: lat,
          longitude: lng,
          jarak_meter: jarak,
          lokasi_valid: 1,
          foto_url: fotoUrl,
          catatan: fields.catatan ? String(fields.catatan) : null,
          metode: "GPS",
          tanggal,
          status_kehadiran: statusKehadiran,
          terlambat_menit: terlambat,
          waktu_absen: waktuServer,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);

      if (jenis === "MASUK") {
        await supabase.from("absensi_status_harian").upsert({
          user_id: authUser.sub,
          tanggal,
          status: statusKehadiran,
          keterangan: "Presensi GPS + Swafoto",
          updated_by: authUser.sub,
          updated_at: waktuServer,
        }, { onConflict: "user_id,tanggal" });
      }

      return jsonRes(req, 201, {
        success: true,
        message: `Absensi ${jenis} berhasil dicatat.`,
        data: { ...created, full_name: authUser.full_name, jabatan: authUser.jabatan },
      });
    }

    if (method === "GET" && pathname === "/api/absensi") {
      let query = supabase
        .from("absensi")
        .select("*, users(full_name, jabatan, username, nipd)")
        .order("id", { ascending: false })
        .limit(isAdmin ? 100 : 50);
      if (!isAdmin) query = query.eq("user_id", authUser.sub);

      const { data } = await query;
      const rows = (data || []).map((a: Record<string, unknown>) => {
        const u = (a.users || {}) as Record<string, unknown>;
        return {
          ...a,
          full_name: u.full_name,
          jabatan: u.jabatan,
          username: u.username,
          nipd: u.nipd,
        };
      });
      return jsonRes(req, 200, { success: true, data: rows });
    }

    // Rekap Absensi Harian & Bulanan + CSV
    if (method === "GET" && pathname === "/api/admin/absensi/rekap") {
      const mode = (url.searchParams.get("mode") || "harian").toLowerCase();
      const tanggal = (url.searchParams.get("tanggal") || todayWibYmd()).trim();
      const bulan = (url.searchParams.get("bulan") || tanggal.slice(0, 7)).trim();
      const q = (url.searchParams.get("q") || "").trim().toLowerCase();
      const jab = (url.searchParams.get("jabatan") || "").trim().toLowerCase();
      const statusFilter = (url.searchParams.get("status") || "").trim();
      const formatOut = (url.searchParams.get("format") || "json").toLowerCase();

      const { data: staffData } = await supabase
        .from("users")
        .select("id, username, nipd, full_name, jabatan, role, aktif")
        .eq("aktif", 1)
        .order("id", { ascending: true });
      const staffList = staffData || [];

      if (mode === "bulanan") {
        const { data: mScans } = await supabase.from("absensi").select("*").like("tanggal", `${bulan}-%`);
        const { data: mOvs } = await supabase.from("absensi_status_harian").select("*").like("tanggal", `${bulan}-%`);
        const rows = staffList
          .filter((u) => (!q || String(u.full_name).toLowerCase().includes(q)) && (!jab || String(u.jabatan).toLowerCase().includes(jab)))
          .map((u) => {
            const uScans = (mScans || []).filter((s) => s.user_id === u.id && s.jenis === "MASUK");
            const uOvs = (mOvs || []).filter((o) => o.user_id === u.id);
            let hadir = uScans.filter((s) => s.status_kehadiran === "Hadir").length;
            let terlambat = uScans.filter((s) => s.status_kehadiran === "Terlambat").length;
            let izin = 0, sakit = 0, cuti = 0, dinas = 0;
            const scannedDates = new Set(uScans.map((s) => s.tanggal));
            for (const ov of uOvs) {
              if (!scannedDates.has(ov.tanggal)) {
                if (ov.status === "Hadir") hadir++;
                else if (ov.status === "Terlambat") terlambat++;
              }
              if (ov.status === "Izin") izin++;
              else if (ov.status === "Sakit") sakit++;
              else if (ov.status === "Cuti") cuti++;
              else if (ov.status === "Dinas Luar") dinas++;
            }
            return {
              user_id: u.id,
              nipd: u.nipd || "-",
              full_name: u.full_name,
              jabatan: u.jabatan,
              bulan,
              total_hadir: hadir + terlambat,
              tepat_waktu: hadir,
              terlambat,
              izin,
              sakit,
              cuti,
              dinas_luar: dinas,
            };
          });

        if (formatOut === "csv") {
          const header = ["NIPD", "Nama Perangkat", "Jabatan", "Bulan", "Total Hadir", "Tepat Waktu", "Terlambat", "Izin", "Sakit", "Cuti", "Dinas Luar"];
          const csv = [
            header.join(","),
            ...rows.map((r) => [r.nipd, r.full_name, r.jabatan, r.bulan, r.total_hadir, r.tepat_waktu, r.terlambat, r.izin, r.sakit, r.cuti, r.dinas_luar].map(escapeCsvCell).join(",")),
          ].join("\r\n");
          return new Response(csv, {
            status: 200,
            headers: buildHeaders(req, {
              "Content-Type": "text/csv; charset=utf-8",
              "Content-Disposition": `attachment; filename="Rekap-Bulanan-Absensi-${bulan}.csv"`,
            }),
          });
        }
        return jsonRes(req, 200, { success: true, data: { mode: "bulanan", bulan, rows } });
      }

      const { data: dScans } = await supabase.from("absensi").select("*").eq("tanggal", tanggal);
      const { data: dOvs } = await supabase.from("absensi_status_harian").select("*").eq("tanggal", tanggal);

      const allDaily = staffList.map((u) => {
        const masuk = (dScans || []).find((s) => s.user_id === u.id && s.jenis === "MASUK");
        const pulang = (dScans || []).find((s) => s.user_id === u.id && s.jenis === "PULANG");
        const ov = (dOvs || []).find((o) => o.user_id === u.id);
        const st = ov ? ov.status : (masuk ? (masuk.status_kehadiran || "Hadir") : "Belum Hadir");
        return {
          user_id: u.id,
          nipd: u.nipd || "-",
          full_name: u.full_name,
          jabatan: u.jabatan,
          tanggal,
          waktu_masuk: masuk ? masuk.waktu_absen : null,
          waktu_pulang: pulang ? pulang.waktu_absen : null,
          metode: masuk ? masuk.metode : (ov ? "ADMIN" : "-"),
          status_kehadiran: st,
          terlambat_menit: masuk ? (masuk.terlambat_menit || 0) : 0,
          keterangan: ov ? (ov.keterangan || "") : (masuk ? (masuk.catatan || "") : ""),
          foto_url: masuk ? masuk.foto_url : null,
        };
      });

      const summary = {
        total_perangkat: allDaily.length,
        hadir: allDaily.filter((r) => r.status_kehadiran === "Hadir" || r.status_kehadiran === "Terlambat").length,
        terlambat: allDaily.filter((r) => r.status_kehadiran === "Terlambat").length,
        izin_cuti_dinas: allDaily.filter((r) => ["Izin", "Sakit", "Cuti", "Dinas Luar", "Libur"].includes(String(r.status_kehadiran))).length,
        belum_hadir: allDaily.filter((r) => r.status_kehadiran === "Belum Hadir").length,
      };

      const filtered = allDaily.filter((r) =>
        (!q || String(r.full_name).toLowerCase().includes(q)) &&
        (!jab || String(r.jabatan).toLowerCase().includes(jab)) &&
        (!statusFilter || r.status_kehadiran === statusFilter),
      );

      if (formatOut === "csv") {
        const header = ["Tanggal", "NIPD", "Nama Perangkat", "Jabatan", "Status Kehadiran", "Waktu Masuk", "Waktu Pulang", "Metode", "Keterlambatan (Menit)", "Keterangan"];
        const csv = [
          header.join(","),
          ...filtered.map((r) => [r.tanggal, r.nipd, r.full_name, r.jabatan, r.status_kehadiran, r.waktu_masuk || "-", r.waktu_pulang || "-", r.metode, r.terlambat_menit, r.keterangan].map(escapeCsvCell).join(",")),
        ].join("\r\n");
        return new Response(csv, {
          status: 200,
          headers: buildHeaders(req, {
            "Content-Type": "text/csv; charset=utf-8",
            "Content-Disposition": `attachment; filename="Rekap-Harian-Absensi-${tanggal}.csv"`,
          }),
        });
      }

      return jsonRes(req, 200, { success: true, data: { mode: "harian", tanggal, summary, rows: filtered } });
    }

    if (method === "PUT" && pathname === "/api/admin/absensi/status-harian") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const userId = Number(fields.user_id);
      const tanggal = String(fields.tanggal || todayWibYmd()).trim();
      const status = String(fields.status || "").trim();
      const keterangan = String(fields.keterangan || "").trim();
      if (!VALID_KEHADIRAN_STATUS.includes(status)) return errRes(req, 400, "Status kehadiran tidak valid.");

      await supabase.from("absensi_status_harian").upsert({
        user_id: userId,
        tanggal,
        status,
        keterangan,
        updated_by: authUser.sub,
        updated_at: nowWibIso(),
      }, { onConflict: "user_id,tanggal" });

      return jsonRes(req, 200, { success: true, message: "Status kehadiran diperbarui.", data: { user_id: userId, tanggal, status, keterangan } });
    }

    // Dashboard Summary
    if (method === "GET" && pathname === "/api/admin/dashboard") {
      const nowSec = Math.floor(Date.now() / 1000);
      await syncExpiredQrSessions(nowSec);

      const [
        { count: total_surat },
        { count: surat_proses },
        { count: surat_siap },
        { count: total_pengaduan },
        { count: pengaduan_aktif },
        { count: total_berita },
        { count: total_agenda },
        { count: total_absensi },
        { count: total_pemerintahan },
        { count: total_lembaga },
        { count: total_umkm },
        { count: total_galeri },
        { count: total_qr_perangkat },
        { data: activeQr },
      ] = await Promise.all([
        supabase.from("pengajuan_surat").select("id", { count: "exact", head: true }),
        supabase.from("pengajuan_surat").select("id", { count: "exact", head: true }).in("status", ["Menunggu", "Proses"]),
        supabase.from("pengajuan_surat").select("id", { count: "exact", head: true }).eq("status", "Siap"),
        supabase.from("pengaduan").select("id", { count: "exact", head: true }),
        supabase.from("pengaduan").select("id", { count: "exact", head: true }).in("status", ["Menunggu", "Diproses", "Ditindaklanjuti"]),
        supabase.from("berita").select("id", { count: "exact", head: true }),
        supabase.from("agenda").select("id", { count: "exact", head: true }),
        supabase.from("absensi").select("id", { count: "exact", head: true }),
        supabase.from("pemerintahan").select("id", { count: "exact", head: true }),
        supabase.from("lembaga").select("id", { count: "exact", head: true }),
        supabase.from("umkm").select("id", { count: "exact", head: true }),
        supabase.from("galeri_foto").select("id", { count: "exact", head: true }),
        supabase.from("perangkat_qr_codes").select("id", { count: "exact", head: true }).eq("is_active", 1),
        supabase.from("qr_absensi_sessions").select("id").eq("is_active", 1).limit(1).maybeSingle(),
      ]);

      return jsonRes(req, 200, {
        success: true,
        data: {
          total_surat: total_surat || 0,
          surat_proses: surat_proses || 0,
          surat_siap: surat_siap || 0,
          total_pengaduan: total_pengaduan || 0,
          pengaduan_aktif: pengaduan_aktif || 0,
          total_berita: total_berita || 0,
          total_agenda: total_agenda || 0,
          total_absensi: total_absensi || 0,
          total_pemerintahan: total_pemerintahan || 0,
          total_lembaga: total_lembaga || 0,
          total_umkm: total_umkm || 0,
          total_galeri: total_galeri || 0,
          total_qr_perangkat: total_qr_perangkat || 0,
          qr_session_active: Boolean(activeQr),
        },
      });
    }

    // Surat & Pengaduan Admin Actions
    const suratStMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)\/status$/);
    if (method === "PATCH" && suratStMatch) {
      const id = Number(suratStMatch[1]);
      const { data: ex } = await supabase.from("pengajuan_surat").select("*").eq("id", id).maybeSingle();
      if (!ex) return errRes(req, 404, "Pengajuan surat tidak ditemukan.");
      const fields = await parseBody(req);
      const st = String(fields.status || "").trim();
      if (!VALID_SURAT_STATUS.includes(st)) return errRes(req, 400, "Status surat tidak valid.");
      const catatan = fields.catatan_admin !== undefined ? String(fields.catatan_admin) : ex.catatan_admin;
      const hist = parseJsonSafe<Record<string, unknown>[]>(ex.riwayat_json, []);
      hist.push({ status: st, waktu: nowWibIso(), keterangan: catatan ? `Status diperbarui: ${catatan}` : `Status diubah menjadi ${st}.` });

      const { data: updated } = await supabase
        .from("pengajuan_surat")
        .update({ status: st, catatan_admin: catatan, riwayat_json: JSON.stringify(hist), updated_at: new Date().toISOString() })
        .eq("id", id)
        .select("*")
        .single();
      return jsonRes(req, 200, { success: true, data: { ...updated, riwayat: hist } });
    }

    const suratDelMatch = pathname.match(/^\/api\/admin\/surat\/(\d+)$/);
    if (method === "DELETE" && suratDelMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      await supabase.from("pengajuan_surat").delete().eq("id", Number(suratDelMatch[1]));
      return jsonRes(req, 200, { success: true, message: "Pengajuan surat dihapus." });
    }

    const aduStMatch = pathname.match(/^\/api\/admin\/pengaduan\/(\d+)\/status$/);
    if (method === "PATCH" && aduStMatch) {
      const id = Number(aduStMatch[1]);
      const { data: ex } = await supabase.from("pengaduan").select("*").eq("id", id).maybeSingle();
      if (!ex) return errRes(req, 404, "Pengaduan tidak ditemukan.");
      const fields = await parseBody(req);
      const st = String(fields.status || "").trim();
      if (!VALID_PENGADUAN_STATUS.includes(st)) return errRes(req, 400, "Status pengaduan tidak valid.");
      const tanggapan = fields.tanggapan_admin !== undefined ? String(fields.tanggapan_admin) : ex.tanggapan_admin;
      const hist = parseJsonSafe<Record<string, unknown>[]>(ex.riwayat_json, []);
      hist.push({ status: st, waktu: nowWibIso(), keterangan: tanggapan ? `Tindak lanjut desa: ${tanggapan}` : `Status diubah menjadi ${st}.` });

      const { data: updated } = await supabase
        .from("pengaduan")
        .update({ status: st, tanggapan_admin: tanggapan, riwayat_json: JSON.stringify(hist), updated_at: new Date().toISOString() })
        .eq("id", id)
        .select("*")
        .single();
      return jsonRes(req, 200, { success: true, data: { ...updated, riwayat: hist } });
    }

    const aduDelMatch = pathname.match(/^\/api\/admin\/pengaduan\/(\d+)$/);
    if (method === "DELETE" && aduDelMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      await supabase.from("pengaduan").delete().eq("id", Number(aduDelMatch[1]));
      return jsonRes(req, 200, { success: true, message: "Pengaduan dihapus." });
    }

    // Berita CRUD
    if (method === "POST" && pathname === "/api/admin/berita") {
      const fields = await parseBody(req);
      const judul = String(fields.judul || "").trim();
      const isi = String(fields.isi_lengkap || "").trim();
      if (!judul || !isi) return errRes(req, 400, "Judul dan isi berita wajib diisi.");
      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const uploadedGambar = await uploadValidatedImage(rawFoto, "berita", false);
      const gambarUrl = uploadedGambar || (fields.gambar_url ? String(fields.gambar_url).trim() : null);
      const { data: created, error } = await supabase
        .from("berita")
        .insert({
          judul,
          tanggal: String(fields.tanggal || formatIndonesianDate()),
          snippet: String(fields.snippet || (isi.length > 100 ? `${isi.slice(0, 100)}...` : isi)),
          isi_lengkap: isi,
          gambar_url: gambarUrl,
          is_published: fields.is_published === false ? 0 : 1,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, data: created });
    }

    const beritaIdMatch = pathname.match(/^\/api\/admin\/berita\/(\d+)$/);
    if (beritaIdMatch) {
      const id = Number(beritaIdMatch[1]);
      if (method === "PUT") {
        const { data: ex } = await supabase.from("berita").select("*").eq("id", id).maybeSingle();
        if (!ex) return errRes(req, 404, "Berita tidak ditemukan.");
        const fields = await parseBody(req);
        let gambarUrl = ex.gambar_url;
        const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
        if (rawFoto) {
          const uploadedGambar = await uploadValidatedImage(rawFoto, "berita", false);
          if (uploadedGambar) {
            await deleteStorageObjectByUrl(ex.gambar_url);
            gambarUrl = uploadedGambar;
          }
        } else if (fields.remove_foto === true || fields.remove_foto === "1") {
          await deleteStorageObjectByUrl(ex.gambar_url);
          gambarUrl = null;
        } else if (fields.gambar_url !== undefined) {
          gambarUrl = fields.gambar_url ? String(fields.gambar_url).trim() : null;
        }

        const { data: updated, error } = await supabase
          .from("berita")
          .update({
            judul: fields.judul !== undefined ? String(fields.judul).trim() : ex.judul,
            tanggal: fields.tanggal !== undefined ? String(fields.tanggal).trim() : ex.tanggal,
            snippet: fields.snippet !== undefined ? String(fields.snippet).trim() : ex.snippet,
            isi_lengkap: fields.isi_lengkap !== undefined ? String(fields.isi_lengkap).trim() : ex.isi_lengkap,
            gambar_url: gambarUrl,
            is_published: fields.is_published !== undefined ? (fields.is_published ? 1 : 0) : ex.is_published,
            updated_at: new Date().toISOString(),
          })
          .eq("id", id)
          .select("*")
          .single();
        if (error) return errRes(req, 500, error.message);
        return jsonRes(req, 200, { success: true, data: updated });
      }
      if (method === "DELETE") {
        if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
        const { data: ex } = await supabase.from("berita").select("gambar_url").eq("id", id).maybeSingle();
        await supabase.from("berita").delete().eq("id", id);
        if (ex?.gambar_url) await deleteStorageObjectByUrl(ex.gambar_url);
        return jsonRes(req, 200, { success: true, message: "Berita dihapus." });
      }
    }

    // Agenda CRUD
    if (method === "POST" && pathname === "/api/admin/agenda") {
      const fields = await parseBody(req);
      const judul = String(fields.judul || "").trim();
      const waktu = String(fields.waktu_label || "").trim();
      if (!judul || !waktu) return errRes(req, 400, "Judul dan waktu agenda wajib diisi.");
      const { data: created, error } = await supabase
        .from("agenda")
        .insert({ judul, waktu_label: waktu, lokasi: fields.lokasi || null, deskripsi: fields.deskripsi || null })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, data: created });
    }

    const agendaIdMatch = pathname.match(/^\/api\/admin\/agenda\/(\d+)$/);
    if (agendaIdMatch) {
      const id = Number(agendaIdMatch[1]);
      if (method === "PUT") {
        const fields = await parseBody(req);
        const { data: updated } = await supabase
          .from("agenda")
          .update({
            judul: String(fields.judul || "").trim(),
            waktu_label: String(fields.waktu_label || "").trim(),
            lokasi: fields.lokasi ?? "",
            deskripsi: fields.deskripsi ?? "",
          })
          .eq("id", id)
          .select("*")
          .single();
        return jsonRes(req, 200, { success: true, data: updated });
      }
      if (method === "DELETE") {
        if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
        await supabase.from("agenda").delete().eq("id", id);
        return jsonRes(req, 200, { success: true, message: "Agenda dihapus." });
      }
    }

    // Profil Desa Update
    if (method === "PUT" && pathname === "/api/admin/profil") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const patch: Record<string, unknown> = { updated_at: new Date().toISOString() };
      for (const k of ["sejarah", "visi", "misi", "email", "telepon", "alamat"]) {
        if (fields[k] !== undefined) patch[k] = String(fields[k]);
      }
      if (Array.isArray(fields.statistik)) patch.statistik_json = JSON.stringify(fields.statistik);
      const { data: updated } = await supabase.from("profil_desa").update(patch).eq("id", 1).select("*").single();
      return jsonRes(req, 200, { success: true, data: formatProfilRow(updated) });
    }

    // Pemerintahan CRUD
    if (method === "POST" && pathname === "/api/admin/pemerintahan") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const nama = String(fields.nama || "").trim();
      const jabatan = String(fields.jabatan || "").trim();
      if (!nama || !jabatan) return errRes(req, 400, "Nama dan jabatan wajib diisi.");
      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const fotoUrl = await uploadValidatedImage(rawFoto, "perangkat", false);
      const { data: created, error } = await supabase
        .from("pemerintahan")
        .insert({
          nama,
          jabatan,
          level: VALID_PEM_LEVEL.includes(String(fields.level)) ? fields.level : "sub",
          urutan: Number(fields.urutan || 0),
          foto_url: fotoUrl,
          deskripsi: String(fields.deskripsi || "").trim(),
          kontak: String(fields.kontak || "").trim(),
          aktif: fields.aktif === false || fields.aktif === 0 || fields.aktif === "0" ? 0 : 1,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, data: created });
    }

    const pemIdMatch = pathname.match(/^\/api\/admin\/pemerintahan\/(\d+)$/);
    if (pemIdMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const id = Number(pemIdMatch[1]);
      if (method === "PUT" || method === "PATCH") {
        const { data: ex } = await supabase.from("pemerintahan").select("*").eq("id", id).maybeSingle();
        if (!ex) return errRes(req, 404, "Data perangkat desa tidak ditemukan.");
        const fields = await parseBody(req);
        let fotoUrl = ex.foto_url;
        const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
        if (rawFoto) fotoUrl = await uploadValidatedImage(rawFoto, "perangkat", false);
        else if (fields.remove_foto === true || fields.remove_foto === "1") fotoUrl = null;

        const { data: updated } = await supabase
          .from("pemerintahan")
          .update({
            nama: fields.nama !== undefined ? String(fields.nama).trim() : ex.nama,
            jabatan: fields.jabatan !== undefined ? String(fields.jabatan).trim() : ex.jabatan,
            level: VALID_PEM_LEVEL.includes(String(fields.level)) ? fields.level : ex.level,
            urutan: fields.urutan !== undefined ? Number(fields.urutan) : ex.urutan,
            foto_url: fotoUrl,
            deskripsi: fields.deskripsi !== undefined ? String(fields.deskripsi).trim() : ex.deskripsi,
            kontak: fields.kontak !== undefined ? String(fields.kontak).trim() : ex.kontak,
            aktif: fields.aktif !== undefined
              ? (fields.aktif === false || fields.aktif === 0 || fields.aktif === "0" ? 0 : 1)
              : ex.aktif,
            updated_at: new Date().toISOString(),
          })
          .eq("id", id)
          .select("*")
          .single();
        return jsonRes(req, 200, { success: true, data: updated });
      }
      if (method === "DELETE") {
        await supabase.from("pemerintahan").delete().eq("id", id);
        return jsonRes(req, 200, { success: true, message: "Data perangkat desa dihapus." });
      }
    }

    // Lembaga CRUD
    if (method === "POST" && pathname === "/api/admin/lembaga") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const { data: created, error } = await supabase
        .from("lembaga")
        .insert({
          nama: String(fields.nama || "").trim(),
          pimpinan: String(fields.pimpinan || "").trim(),
          deskripsi: String(fields.deskripsi || "").trim(),
          pengurus_json: Array.isArray(fields.pengurus) ? JSON.stringify(fields.pengurus) : "[]",
          urutan: Number(fields.urutan || 0),
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, data: formatLembagaRow(created) });
    }

    const lembagaIdMatch = pathname.match(/^\/api\/admin\/lembaga\/(\d+)$/);
    if (lembagaIdMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const id = Number(lembagaIdMatch[1]);
      if (method === "PUT") {
        const fields = await parseBody(req);
        const { data: updated } = await supabase
          .from("lembaga")
          .update({
            nama: String(fields.nama || "").trim(),
            pimpinan: String(fields.pimpinan || "").trim(),
            deskripsi: String(fields.deskripsi || "").trim(),
          })
          .eq("id", id)
          .select("*")
          .single();
        return jsonRes(req, 200, { success: true, data: formatLembagaRow(updated) });
      }
      if (method === "DELETE") {
        await supabase.from("lembaga").delete().eq("id", id);
        return jsonRes(req, 200, { success: true, message: "Lembaga dihapus." });
      }
    }

    // UMKM CRUD
    if (method === "POST" && pathname === "/api/admin/umkm") {
      const fields = await parseBody(req);
      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const uploaded = await uploadValidatedImage(rawFoto, "umkm", false);
      const fotoUrl = uploaded || (fields.foto_url ? String(fields.foto_url).trim() : null);
      const { data: created, error } = await supabase
        .from("umkm")
        .insert({
          nama: String(fields.nama || "").trim(),
          kategori: String(fields.kategori || "").trim(),
          pelaku_usaha: String(fields.pelaku_usaha || "").trim(),
          lokasi: String(fields.lokasi || "Desa Cibinuang").trim(),
          deskripsi: String(fields.deskripsi || "").trim(),
          info_unggulan: String(fields.info_unggulan || "").trim(),
          kontak_wa: String(fields.kontak_wa || "").trim(),
          foto_url: fotoUrl,
          urutan: Number(fields.urutan || 0),
          aktif: fields.aktif === false || fields.aktif === 0 || fields.aktif === "0" ? 0 : 1,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, data: created });
    }

    const umkmIdMatch = pathname.match(/^\/api\/admin\/umkm\/(\d+)$/);
    if (umkmIdMatch) {
      const id = Number(umkmIdMatch[1]);
      if (method === "PUT" || method === "PATCH") {
        const { data: ex } = await supabase.from("umkm").select("*").eq("id", id).maybeSingle();
        if (!ex) return errRes(req, 404, "Data UMKM tidak ditemukan.");
        const fields = await parseBody(req);
        let fotoUrl = fields.foto_url !== undefined ? String(fields.foto_url).trim() : ex.foto_url;
        const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
        if (rawFoto) fotoUrl = await uploadValidatedImage(rawFoto, "umkm", false);

        const { data: updated } = await supabase
          .from("umkm")
          .update({
            nama: fields.nama !== undefined ? String(fields.nama).trim() : ex.nama,
            kategori: fields.kategori !== undefined ? String(fields.kategori).trim() : ex.kategori,
            pelaku_usaha: fields.pelaku_usaha !== undefined ? String(fields.pelaku_usaha).trim() : ex.pelaku_usaha,
            lokasi: fields.lokasi !== undefined ? String(fields.lokasi).trim() : ex.lokasi,
            deskripsi: fields.deskripsi !== undefined ? String(fields.deskripsi).trim() : ex.deskripsi,
            info_unggulan: fields.info_unggulan !== undefined ? String(fields.info_unggulan).trim() : ex.info_unggulan,
            kontak_wa: fields.kontak_wa !== undefined ? String(fields.kontak_wa).trim() : ex.kontak_wa,
            foto_url: fotoUrl,
            urutan: fields.urutan !== undefined ? Number(fields.urutan) : ex.urutan,
            aktif: fields.aktif !== undefined ? (fields.aktif ? 1 : 0) : ex.aktif,
            updated_at: new Date().toISOString(),
          })
          .eq("id", id)
          .select("*")
          .single();
        return jsonRes(req, 200, { success: true, data: updated });
      }
      if (method === "DELETE") {
        if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
        await supabase.from("umkm").delete().eq("id", id);
        return jsonRes(req, 200, { success: true, message: "Data UMKM dihapus." });
      }
    }

    // Manual Logical JSON Backup for Supabase Free Tier (since Supabase Free excludes automated PITR backups!)
    if (pathname === "/api/admin/backups" && method === "GET") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const { data: files } = await supabase.storage.from(PRIVATE_BUCKET).list("backups", {
        limit: 20,
        sortBy: { column: "created_at", order: "desc" },
      });
      const backups = (files || [])
        .filter((f) => f.name.endsWith(".json"))
        .map((f) => ({
          filename: f.name,
          size_kb: Math.round(((f.metadata?.size || 0) / 1024) * 10) / 10,
          created_at: f.created_at,
        }));
      return jsonRes(req, 200, {
        success: true,
        data: { backups, db_engine: "Supabase PostgreSQL 15+ (Free Tier)" },
      });
    }

    if (pathname === "/api/admin/backups" && method === "POST") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const tables = [
        "profil_desa", "pemerintahan", "lembaga", "berita", "agenda",
        "jenis_surat", "umkm", "galeri_foto", "pengaturan_absensi",
        "perangkat_qr_codes", "absensi_sesi_kerja",
        "pengajuan_surat", "pengaduan", "absensi", "absensi_status_harian",
      ];
      const dump: Record<string, unknown> = {
        exported_at: new Date().toISOString(),
        service: "Desa Cibinuang PostgreSQL Logical Backup",
        tables: {},
      };
      for (const t of tables) {
        const { data } = await supabase.from(t).select("*");
        (dump.tables as Record<string, unknown>)[t] = data || [];
      }
      const jsonBytes = enc.encode(JSON.stringify(dump, null, 2));
      const ts = new Date().toISOString().replace(/[:.]/g, "-");
      const filename = `cibinuang_pg_backup_${ts}.json`;
      const { error } = await supabase.storage
        .from(PRIVATE_BUCKET)
        .upload(`backups/${filename}`, jsonBytes, { contentType: "application/json", upsert: true });
      if (error) return errRes(req, 500, `Gagal menyimpan backup ke Storage privat: ${error.message}`);

      return jsonRes(req, 201, {
        success: true,
        message: `Backup database PostgreSQL berhasil disimpan (${filename}).`,
        data: { filename, size_bytes: jsonBytes.length, created_at: new Date().toISOString() },
      });
    }

    const dlBackupMatch = pathname.match(/^\/api\/admin\/backups\/([^/]+)$/);
    if (method === "GET" && dlBackupMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fname = decodeURIComponent(dlBackupMatch[1]).replace(/[^a-zA-Z0-9._-]/g, "");
      const { data, error } = await supabase.storage.from(PRIVATE_BUCKET).download(`backups/${fname}`);
      if (error || !data) return errRes(req, 404, "File backup tidak ditemukan.");
      return new Response(data, {
        status: 200,
        headers: buildHeaders(req, {
          "Content-Type": "application/json; charset=utf-8",
          "Content-Disposition": `attachment; filename="${fname}"`,
        }),
      });
    }

    // ==================== GALERI FOTO / MANAJEMEN FOTO DESA CRUD ====================
    if (method === "POST" && pathname === "/api/admin/galeri") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const judul = String(fields.judul || "").trim();
      if (!judul) return errRes(req, 400, "Judul foto wajib diisi.");
      const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
      const uploadedUrl = await uploadValidatedImage(rawFoto, "galeri", false);
      const fotoUrl = uploadedUrl || (fields.foto_url ? String(fields.foto_url).trim() : null);
      if (!fotoUrl) return errRes(req, 400, "File foto wajib diunggah atau diisi URL gambarnya.");

      const { data: created, error } = await supabase
        .from("galeri_foto")
        .insert({
          judul,
          deskripsi: String(fields.deskripsi || "").trim(),
          kategori: String(fields.kategori || "Kegiatan desa").trim(),
          penempatan: String(fields.penempatan || "galeri").trim(),
          foto_url: fotoUrl,
          storage_path: uploadedUrl ? fotoUrl.split("/").pop() : null,
          urutan: Number(fields.urutan || 0),
          is_featured: fields.is_featured === true || fields.is_featured === 1 || fields.is_featured === "1" ? 1 : 0,
          aktif: fields.aktif === false || fields.aktif === 0 || fields.aktif === "0" ? 0 : 1,
        })
        .select("*")
        .single();
      if (error) return errRes(req, 500, error.message);
      return jsonRes(req, 201, { success: true, message: "Foto berhasil ditambahkan ke Galeri Desa.", data: created });
    }

    const galeriIdMatch = pathname.match(/^\/api\/admin\/galeri\/(\d+)$/);
    if (galeriIdMatch) {
      const id = Number(galeriIdMatch[1]);
      if (method === "PUT" || method === "PATCH") {
        if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
        const { data: ex } = await supabase.from("galeri_foto").select("*").eq("id", id).maybeSingle();
        if (!ex) return errRes(req, 404, "Foto tidak ditemukan.");
        const fields = await parseBody(req);
        let fotoUrl = fields.foto_url !== undefined && String(fields.foto_url).trim()
          ? String(fields.foto_url).trim()
          : ex.foto_url;
        let storagePath = ex.storage_path;
        const rawFoto = (fields._file_foto as Uint8Array) || (fields.foto_base64 as string) || null;
        if (rawFoto) {
          const uploadedUrl = await uploadValidatedImage(rawFoto, "galeri", false);
          if (uploadedUrl) {
            if (ex.storage_path) {
              await supabase.storage.from(PUBLIC_BUCKET).remove([String(ex.storage_path)]);
            }
            fotoUrl = uploadedUrl;
            storagePath = uploadedUrl.split("/").pop() || null;
          }
        }

        const { data: updated, error } = await supabase
          .from("galeri_foto")
          .update({
            judul: fields.judul !== undefined ? String(fields.judul).trim() : ex.judul,
            deskripsi: fields.deskripsi !== undefined ? String(fields.deskripsi).trim() : ex.deskripsi,
            kategori: fields.kategori !== undefined ? String(fields.kategori).trim() : ex.kategori,
            penempatan: fields.penempatan !== undefined ? String(fields.penempatan).trim() : ex.penempatan,
            foto_url: fotoUrl,
            storage_path: storagePath,
            urutan: fields.urutan !== undefined ? Number(fields.urutan) : ex.urutan,
            is_featured: fields.is_featured !== undefined
              ? (fields.is_featured === true || fields.is_featured === 1 || fields.is_featured === "1" ? 1 : 0)
              : ex.is_featured,
            aktif: fields.aktif !== undefined
              ? (fields.aktif === false || fields.aktif === 0 || fields.aktif === "0" ? 0 : 1)
              : ex.aktif,
            updated_at: new Date().toISOString(),
          })
          .eq("id", id)
          .select("*")
          .single();
        if (error) return errRes(req, 500, error.message);
        return jsonRes(req, 200, { success: true, message: "Data foto berhasil diperbarui.", data: updated });
      }
      if (method === "DELETE") {
        if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
        const { data: ex } = await supabase.from("galeri_foto").select("storage_path").eq("id", id).maybeSingle();
        if (!ex) return errRes(req, 404, "Foto tidak ditemukan.");
        if (ex.storage_path) {
          await supabase.storage.from(PUBLIC_BUCKET).remove([String(ex.storage_path)]);
        }
        await supabase.from("galeri_foto").delete().eq("id", id);
        return jsonRes(req, 200, { success: true, message: "Foto dihapus dari galeri." });
      }
    }

    // ==================== MANAJEMEN QR PERMANEN PERANGKAT DESA & SESI KERJA 12 JAM ====================

    async function syncPemerintahanToUsersPg() {
      const [{ data: pemRows }, { data: userRows }] = await Promise.all([
        supabase.from("pemerintahan").select("*").order("urutan", { ascending: true }),
        supabase.from("users").select("*"),
      ]);
      const users = userRows || [];
      for (const p of pemRows || []) {
        const baseName = String(p.nama || "").split(",")[0].trim().toLowerCase();
        const matched = users.find((u) => String(u.full_name || "").split(",")[0].trim().toLowerCase() === baseName);
        if (!matched) {
          const slug = baseName.replace(/[^a-z0-9]+/g, "_").replace(/^_|_$/g, "") || "perangkat";
          const uname = `${slug}_${p.id}`;
          const nipd = `CBN-SOTK-${String(p.id).padStart(3, "0")}`;
          const defaultPwHash = await hashPasswordPbkdf2("123456");
          await supabase.from("users").insert({
            username: uname,
            nipd,
            password_hash: defaultPwHash,
            full_name: p.nama,
            jabatan: p.jabatan,
            role: "perangkat",
            aktif: p.aktif,
          });
        }
      }
    }

    if (method === "GET" && pathname === "/api/absensi/my-session") {
      const nowSec = Math.floor(Date.now() / 1000);
      await supabase
        .from("absensi_sesi_kerja")
        .update({ is_active: 0, ended_at_epoch: nowSec })
        .eq("is_active", 1)
        .lte("expires_at_epoch", nowSec);

      const [{ data: myQr }, { data: activeSes }, { data: cfg }] = await Promise.all([
        supabase.from("perangkat_qr_codes").select("id, qr_uid, label_nama, label_jabatan, is_active, created_at").eq("user_id", authUser.sub).maybeSingle(),
        supabase.from("absensi_sesi_kerja").select("*").eq("user_id", authUser.sub).eq("is_active", 1).gt("expires_at_epoch", nowSec).order("id", { ascending: false }).limit(1).maybeSingle(),
        supabase.from("pengaturan_absensi").select("*").eq("id", 1).maybeSingle(),
      ]);

      return jsonRes(req, 200, {
        success: true,
        data: {
          has_permanent_qr: Boolean(myQr),
          qr_active: myQr ? Number(myQr.is_active) === 1 : false,
          qr_uid: myQr ? myQr.qr_uid : null,
          active_work_session: activeSes
            ? { ...activeSes, remaining_seconds: Math.max(0, Number(activeSes.expires_at_epoch) - nowSec) }
            : null,
          durasi_sesi_jam: cfg ? Number(cfg.durasi_sesi_jam) : 12,
          server_now_epoch: nowSec,
        },
      });
    }

    if (method === "GET" && pathname === "/api/admin/qr-perangkat") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      await syncPemerintahanToUsersPg();
      const nowSec = Math.floor(Date.now() / 1000);
      await supabase
        .from("absensi_sesi_kerja")
        .update({ is_active: 0, ended_at_epoch: nowSec })
        .eq("is_active", 1)
        .lte("expires_at_epoch", nowSec);

      const [
        { data: staffUsers },
        { data: qrRows },
        { data: activeSessions },
        { data: recentSessions },
        { data: settingsRow },
      ] = await Promise.all([
        supabase.from("users").select("id, username, nipd, full_name, jabatan, role, aktif").order("id", { ascending: true }),
        supabase.from("perangkat_qr_codes").select("*"),
        supabase.from("absensi_sesi_kerja").select("*").eq("is_active", 1).gt("expires_at_epoch", nowSec),
        supabase.from("absensi_sesi_kerja").select("*, users(full_name, jabatan, nipd)").order("id", { ascending: false }).limit(40),
        supabase.from("pengaturan_absensi").select("*").eq("id", 1).maybeSingle(),
      ]);

      const formattedRecent = (recentSessions || []).map((s: Record<string, unknown>) => {
        const u = (s.users || {}) as Record<string, unknown>;
        return {
          ...s,
          full_name: u.full_name || "-",
          jabatan: u.jabatan || "-",
          nipd: u.nipd || "-",
        };
      });

      const perangkat = (staffUsers || []).map((u) => {
        const qr = (qrRows || []).find((q) => Number(q.user_id) === Number(u.id)) || null;
        const ses = (activeSessions || []).find((s) => Number(s.user_id) === Number(u.id)) || null;
        return {
          user_id: u.id,
          username: u.username,
          nipd: u.nipd || "-",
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
        };
      });

      return jsonRes(req, 200, {
        success: true,
        data: {
          settings: settingsRow || { durasi_sesi_jam: 12, jam_masuk_baku: "08:00", toleransi_menit: 15 },
          server_now_epoch: nowSec,
          perangkat,
          recent_work_sessions: formattedRecent,
        },
      });
    }

    if (method === "POST" && pathname === "/api/admin/qr-perangkat/generate") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      await syncPemerintahanToUsersPg();
      const fields = await parseBody(req);
      const regenerate = fields.regenerate === true || fields.regenerate === "1";
      const generateAll = fields.all === true || fields.all === "1" || fields.mode === "all";
      let targetIds: number[] = [];

      if (generateAll) {
        const { data: activeStaff } = await supabase.from("users").select("id").eq("aktif", 1).order("id", { ascending: true });
        targetIds = (activeStaff || []).map((r) => Number(r.id));
      } else if (Array.isArray(fields.user_ids)) {
        targetIds = fields.user_ids.map(Number).filter((n) => Number.isInteger(n) && n > 0);
      } else if (fields.user_id) {
        targetIds = [Number(fields.user_id)];
      }

      if (targetIds.length === 0) {
        return errRes(req, 400, "Pilih minimal satu perangkat desa untuk dibuatkan QR Code.");
      }

      let createdCount = 0;
      let skippedCount = 0;

      for (const uid of targetIds) {
        const { data: u } = await supabase.from("users").select("*").eq("id", uid).maybeSingle();
        if (!u) continue;
        const { data: existingQr } = await supabase.from("perangkat_qr_codes").select("*").eq("user_id", uid).maybeSingle();
        if (existingQr && !regenerate) {
          skippedCount++;
          continue;
        }
        const qrUid = `PRF-${randomHex(4).toUpperCase()}`;
        const qrToken = `CBNSTF.${qrUid}.${randomHex(20)}`;
        if (existingQr && regenerate) {
          await supabase
            .from("perangkat_qr_codes")
            .update({
              qr_uid: qrUid,
              qr_token: qrToken,
              label_nama: u.full_name,
              label_jabatan: u.jabatan,
              is_active: 1,
              revoked_count: Number(existingQr.revoked_count || 0) + 1,
              updated_at: new Date().toISOString(),
            })
            .eq("id", existingQr.id);
          createdCount++;
        } else {
          await supabase.from("perangkat_qr_codes").insert({
            user_id: uid,
            qr_uid: qrUid,
            qr_token: qrToken,
            label_nama: u.full_name,
            label_jabatan: u.jabatan,
            is_active: 1,
            created_by: authUser.sub,
          });
          createdCount++;
        }
      }

      return jsonRes(req, 201, {
        success: true,
        message: createdCount > 0
          ? `Berhasil menerbitkan ${createdCount} QR Permanen Perangkat Desa${skippedCount > 0 ? ` (${skippedCount} QR lama tetap dipertahankan)` : ""}.`
          : `Seluruh ${skippedCount} perangkat terpilih sudah memiliki QR Permanen aktif.`,
        data: { created_count: createdCount, kept_existing_count: skippedCount },
      });
    }

    const toggleQrMatch = pathname.match(/^\/api\/admin\/qr-perangkat\/(\d+)\/toggle$/);
    if (method === "PATCH" && toggleQrMatch) {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const qrId = Number(toggleQrMatch[1]);
      const { data: ex } = await supabase.from("perangkat_qr_codes").select("*").eq("id", qrId).maybeSingle();
      if (!ex) return errRes(req, 404, "Data QR perangkat tidak ditemukan.");
      const fields = await parseBody(req);
      const nextActive = fields.is_active !== undefined ? (fields.is_active ? 1 : 0) : (Number(ex.is_active) === 1 ? 0 : 1);
      await supabase.from("perangkat_qr_codes").update({ is_active: nextActive, updated_at: new Date().toISOString() }).eq("id", qrId);
      return jsonRes(req, 200, {
        success: true,
        message: nextActive ? `QR Permanen milik ${ex.label_nama} diaktifkan kembali.` : `QR Permanen milik ${ex.label_nama} dinonaktifkan.`,
        data: { id: qrId, is_active: Boolean(nextActive) },
      });
    }

    if (method === "PUT" && pathname === "/api/admin/qr-perangkat/settings") {
      if (!isAdmin) return errRes(req, 403, "Hanya administrator desa yang memiliki izin ini.");
      const fields = await parseBody(req);
      const durasi = Number(fields.durasi_sesi_jam ?? 12);
      if (!Number.isInteger(durasi) || durasi < 1 || durasi > 24) {
        return errRes(req, 400, "Durasi sesi kerja harus antara 1 sampai 24 jam (standar 12 jam).");
      }
      const jamMasuk = String(fields.jam_masuk_baku || "08:00").trim();
      const toleransi = Math.max(0, Number(fields.toleransi_menit ?? 15));
      await supabase.from("pengaturan_absensi").upsert({
        id: 1,
        durasi_sesi_jam: durasi,
        jam_masuk_baku: jamMasuk,
        toleransi_menit: toleransi,
        updated_at: new Date().toISOString(),
      }, { onConflict: "id" });
      return jsonRes(req, 200, {
        success: true,
        message: `Konfigurasi sesi kerja (${durasi} jam) berhasil disimpan.`,
        data: { durasi_sesi_jam: durasi, jam_masuk_baku: jamMasuk, toleransi_menit: toleransi },
      });
    }

    return errRes(req, 404, `Endpoint ${method} ${pathname} tidak ditemukan.`);
  } catch (err: unknown) {
    const e = err as { status?: number; message?: string };
    const status = e?.status || 500;
    const msg = status < 500 && e?.message ? e.message : "Terjadi kesalahan internal pada server.";
    return errRes(req, status, msg);
  }
});
