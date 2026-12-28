# Panduan Zero-Cost Deployment (Rp0 / Bulan, Tanpa Kartu Kredit) — Desa Cibinuang

Dokumen ini merupakan panduan resmi pengaktifan **100% Gratis Permanen (Rp0 / bulan, tanpa kartu kredit, tanpa auto-upgrade berbayar)** untuk **Sistem Informasi dan Pelayanan Publik Terpadu Pemerintah Desa Cibinuang**.

---

## 1. Arsitektur Zero-Cost Production (Rp0 / Bulan)

Seluruh komponen dipisahkan secara bersih menggunakan layanan *Free Tier* permanen yang **tidak mewajibkan kartu kredit**:

| Komponen | Layanan Gratis (Rp0) | Kartu Kredit? | Risiko Tagihan Otomatis? |
|---|---|---|---|
| **1. Website Flutter Web + Subdomain HTTPS** | **Firebase Hosting — Paket Spark** (`https://<project-id>.web.app`) | **Tidak perlu** | **Rp0 (Nol)** — Paket Spark berhenti melayani sementara jika melebihi kuota, tidak pernah menagih uang. |
| **2. Backend REST API Serverless** | **Supabase Edge Functions — Free Plan** (`supabase/functions/api/index.ts`) | **Tidak perlu** | **Rp0 (Nol)** — 500.000 pemanggilan/bulan tanpa kartu kredit. |
| **3. Database Production** | **Supabase PostgreSQL 15+ — Free Plan** (`supabase/migrations/20261229000000_init_desa_cibinuang.sql`) | **Tidak perlu** | **Rp0 (Nol)** — 500 MB database Postgres nyata dengan Row Level Security (RLS) ketat. *(Tidak menggunakan Render Free Postgres yang kedaluwarsa 30/90 hari!).* |
| **4. Penyimpanan Foto & Dokumen** | **Supabase Storage — Free Plan** (`cibinuang-public` & `cibinuang-private`) | **Tidak perlu** | **Rp0 (Nol)** — 1 GB penyimpanan persisten (bukan filesystem sementara), foto pengaduan warga tertutup dari akses publik (`403`). |
| **5. Hosting APK Android Release & CI/CD** | **GitHub Releases + Firebase Hosting `/downloads/` + GitHub Actions** | **Tidak perlu** | **Rp0 (Nol)** — Repository publik mendapat menit CI/CD & hosting rilis APK HTTPS gratis. |

---

## 2. Batasan Paket Gratis & Mitigasi yang Telah Disiapkan

1. **Firebase Hosting (Spark Plan — Rp0)**:
   - **Kuota**: Storage hingga **10 GB**, transfer data hingga **10 GB / bulan** (~360 MB / hari).
   - **Tips Hemat Kuota**: APK Android (`~68 MB`) telah diarahkan secara utama ke URL HTTPS **GitHub Releases** (`ANDROID_APK_URL`) sehingga unduhan APK oleh ratusan warga **tidak menghabiskan kuota bandwidth 10 GB/bulan Firebase Hosting**.
2. **Supabase Free Plan (PostgreSQL + Storage + Edge Functions — Rp0)**:
   - **Kuota Database**: **500 MB** (cukup untuk >250.000 baris surat, pengaduan, berita, dan rekap absensi desa; jika penuh database hanya berubah ke *read-only*, tidak menagih biaya).
   - **Kuota Storage**: **1 GB** total file (batas unggah aplikasi sudah dikunci maksimal **5 MB per foto** + kompresi `maxWidth: 800, quality: 85` di Flutter sehingga hemat ruang).
   - **Kuota Edge Functions**: **500.000 invocations / bulan** (sangat leluasa untuk trafik desa), *cold start* awal sekitar `150–400 ms`, batas CPU per request `2 detik`.
   - **Bandwidth / Egress**: **5 GB + 5 GB cached egress / bulan**.
   - **Kebijakan Inactivity Pause (7 Hari)**: Proyek Supabase Free otomatis *pause* apabila 7 hari berturut-turut tidak ada query database.
     - **Mitigasi Otomatis**: Workflow `.github/workflows/deploy-production.yml` sudah dilengkapi jadwal cron `supabase-keepalive` setiap **3 hari sekali** yang memanggil `/api/profil` agar database desa tetap aktif tanpa intervensi manual.
   - **Backup Database (Tidak Ada PITR Otomatis di Free Tier)**:
     - **Mitigasi**: Telah disediakan fitur **Backup Logis JSON 11 Tabel** melalui tombol **Buat Backup DB** di Dashboard Admin (`POST /api/admin/backups` → tersimpan di bucket privat `cibinuang-private/backups/` dan bisa diunduh ke PC Balai Desa) serta skrip CLI lokal `npm run backup:supabase` & `npm run restore:supabase`.

---

## 3. Langkah Demi Langkah Aktivasi Online (Hanya Akun Gratis Tanpa Kartu Kredit)

### Langkah 1 — Buat Project Supabase Gratis (Database + Storage + Backend API)
1. Buka https://supabase.com/dashboard dan masuk dengan akun GitHub Anda (**jangan masukkan kartu kredit, tetap di Free Plan $0**).
2. Klik **New Project** → beri nama `desa-cibinuang`, pilih Region **Southeast Asia (Singapore)**, dan catat **Database Password** serta **Project Reference ID** (misal: `abcdefghijklm`).
3. Buka menu **SQL Editor** di Dashboard Supabase → salin seluruh isi file [`supabase/migrations/20261229000000_init_desa_cibinuang.sql`](./supabase/migrations/20261229000000_init_desa_cibinuang.sql) → klik **Run**.
   - Ini langsung membuat ke-12 tabel, mengaktifkan **Row Level Security (RLS)**, membuat bucket `cibinuang-public` & `cibinuang-private`, dan mengisi profil resmi Desa Cibinuang **tanpa data warga fiktif**.
4. Deploy Edge Function `api` (bisa melalui GitHub Actions otomatis pada Langkah 3, atau sekali perintah dari terminal):
   ```bash
   npx supabase login
   npx supabase link --project-ref <PROJECT_REF_SUPABASE>
   npx supabase secrets set APP_JWT_SECRET=$(node -e "console.log(require('crypto').randomBytes(48).toString('hex'))")
   npx supabase functions deploy api --no-verify-jwt --project-ref <PROJECT_REF_SUPABASE>
   ```
5. URL Backend Production HTTPS Anda akan aktif di:
   `https://<PROJECT_REF_SUPABASE>.supabase.co/functions/v1/api`
   *(Uji dengan membuka `https://<PROJECT_REF_SUPABASE>.supabase.co/functions/v1/api/api/health` di browser).*

### Langkah 2 — Buat Project Firebase Hosting Gratis (Paket Spark Rp0)
1. Buka https://console.firebase.google.com → klik **Create a project** (misal `desa-cibinuang-resmi`).
2. Pastikan project tetap berada pada paket **Spark (Free - $0/month)** — **jangan aktifkan Blaze / Billing**.
3. Dari terminal proyek ini, jalankan:
   ```bash
   flutter build web --release --no-tree-shake-icons \
     --dart-define=API_BASE_URL=https://<PROJECT_REF_SUPABASE>.supabase.co/functions/v1/api \
     --dart-define=ANDROID_APK_URL=https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk

   firebase deploy --only hosting --project <FIREBASE_PROJECT_ID_ANDA>
   ```
4. Website resmi Desa Cibinuang langsung aktif dengan HTTPS gratis di:
   `https://<FIREBASE_PROJECT_ID_ANDA>.web.app`

### Langkah 3 — Hubungkan Secrets di GitHub Actions (Auto-Deploy & Anti-Pause Otomatis)
Buka **https://github.com/malikemperor09-dev/desa-cibinuang/settings/secrets/actions**, lalu tambahkan:
- **Variables (`Repository variables`)**:
  - `PRODUCTION_API_URL` = `https://<PROJECT_REF_SUPABASE>.supabase.co/functions/v1/api`
  - `SUPABASE_PROJECT_REF` = `<PROJECT_REF_SUPABASE>`
  - `FIREBASE_PROJECT_ID` = `<FIREBASE_PROJECT_ID_ANDA>`
- **Secrets (`Repository secrets`)**:
  - `SUPABASE_ACCESS_TOKEN` (buat di https://supabase.com/dashboard/account/tokens)
  - `SUPABASE_DB_PASSWORD` (password DB saat membuat project Supabase)
  - `APP_JWT_SECRET` (string acak 64+ karakter untuk tanda tangan token login perangkat desa)
  - `FIREBASE_SERVICE_ACCOUNT` (JSON service account dari Firebase Hosting)
  - `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` (`cibinuang_release`), `ANDROID_KEY_PASSWORD` *(salinan kunci rilis lokal telah dibuat secara aman di luar folder Git pada `C:\Users\UBoy\Downloads\desa_cibinuang_app\signing_keys_DO_NOT_UPLOAD\`)*.

Setelah Variables & Secrets diisi, buka tab **Actions → Zero-Cost Production CI/CD → Run workflow**. GitHub Actions akan otomatis mendeploy backend Supabase, membangun ulang APK Android Release bertanda tangan dengan `API_BASE_URL` production, mengunggahnya ke GitHub Releases, dan mempublikasikan Flutter Web ke Firebase Hosting Spark.

---

## 4. Prosedur Backup Mandiri & Restore Database (Wajib Berkala di Paket Gratis)

1. **Backup 1-Klik dari Dashboard Admin**:
   - Login sebagai `admin` → buka tab **Profil, Lembaga & Backup** → klik **Buat Backup DB** → klik **Unduh** untuk menyimpan file `.json` cadangan database ke komputer Balai Desa.
   - **Segera setelah login pertama**, klik juga **Ganti Kata Sandi** untuk mengganti password awal akun `admin` dan `perangkat`.
2. **Backup & Restore dari Komputer Operator Desa (CLI)**:
   ```bash
   cd backend
   # Ekspor seluruh tabel Supabase PostgreSQL ke file JSON lokal
   SUPABASE_URL=https://<PROJECT_REF>.supabase.co SUPABASE_SERVICE_ROLE_KEY=<SERVICE_ROLE_KEY> npm run backup:supabase

   # Restore kembali data dari file backup JSON
   SUPABASE_URL=https://<PROJECT_REF>.supabase.co SUPABASE_SERVICE_ROLE_KEY=<SERVICE_ROLE_KEY> npm run restore:supabase -- ./data/backups/<nama-file>.json
   ```
