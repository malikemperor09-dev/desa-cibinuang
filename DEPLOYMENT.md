# Panduan Infrastruktur & Realisasi Deployment Production — Desa Cibinuang

Dokumen ini merinci arsitektur produksi, estimasi biaya layanan bulanan, prosedur keamanan, pencadangan (*backup*) database, penandatanganan (*signing*) APK Android, serta langkah aktivasi hosting online untuk **Sistem Informasi dan Pelayanan Publik Terpadu Pemerintah Desa Cibinuang**.

---

## 1. Arsitektur Komponen Production (Terpisah & Terintegrasi)

```
[Warga / Perangkat Desa (Browser & Aplikasi Android)]
        │
        ├── HTTPS ──► Frontend Website (Flutter Web SPA)
        │             Hosting: Firebase Hosting CDN / VPS Caddy
        │             Domain : https://cibinuang.desa.id (atau https://<project-id>.web.app)
        │
        └── HTTPS ──► Backend REST API (Node.js 22 LTS Container)
                      Domain : https://api.cibinuang.desa.id
                      ├── Autentikasi & RBAC : Scrypt Password Hash + HMAC-SHA256 JWT + Rate Limiter
                      ├── Database Production: Persistent Volume SQLite WAL (`/app/data/desa_cibinuang.db`)
                      ├── Backup Snapshot    : Online `VACUUM INTO` (`/app/data/backups/*.db`)
                      └── Penyimpanan File   : Volume Terproteksi (`/app/uploads/`)
                                               • Publik : foto aparatur & UMKM
                                               • Privat : foto pengaduan warga & selfie absensi (`403` tanpa JWT)
```

> **Mengapa mempertahankan Node.js 22 + Persistent SQLite WAL?**
> Backend proyek ini dibangun menggunakan `node:http`, `node:sqlite` (WAL mode + Foreign Keys), dan `node:crypto` tanpa ketergantungan ORM pihak ketiga. Untuk skala pemerintahan desa (~3.000 jiwa penduduk & ~15 perangkat desa), SQLite WAL pada *persistent SSD volume* mampu melayani ribuan pembacaan per detik dengan latensi `< 2 ms`, biaya Rp 0 untuk lisensi database terpisah, serta snapshot backup satu file yang sangat mudah dipulihkan oleh operator desa.

---

## 2. Rekomendasi Infrastruktur Konkret & Estimasi Biaya Bulanan

| Opsi Paket | Frontend Flutter Web | Backend API + Database + Storage | Estimasi Biaya / Bulan | Cocok Untuk |
|------------|----------------------|----------------------------------|------------------------|-------------|
| **Opsi A (Direkomendasikan — Pemerintah Desa)** | **Firebase Hosting** (Gratis s.d. 10 GB storage & SSL otomatis) | **VPS Cloud Indonesia** (1–2 vCPU, 2 GB RAM, 20–40 GB NVMe SSD + Docker & Caddy HTTPS, mis. IDCloudHost / Biznet Gio / DigitalOcean Singapore) | **Rp 65.000 – Rp 120.000 / bln** (+ domain resmi `.desa.id` ~Rp 55.000 / tahun via Kementerian Komdigi) | Kontrol penuh data warga di server desa, IP Indonesia cepat, backup & storage file leluasa |
| **Opsi B (Managed PaaS Cloud)** | **Firebase Hosting** (Gratis Spark Tier) | **Render.com Starter** (`render.yaml` siap pakai) atau **Fly.io Singapore (`sin`)** (`backend/fly.toml` siap pakai) + Persistent Disk 2 GB | **USD $5 – $7.50 / bln** (~Rp 80.000 – Rp 120.000 / bln) | Tanpa kelola OS Linux manual, auto-deploy langsung saat `git push` ke GitHub |

---

## 3. Langkah Aktivasi Production

### A. Menjalankan Backend + Database Production
#### Menggunakan VPS (Docker Compose + Caddy HTTPS Otomatis)
1. Masuk SSH ke VPS Ubuntu 22.04/24.04 dan clone repository:
   ```bash
   git clone https://github.com/malikemperor09-dev/desa-cibinuang.git
   cd desa-cibinuang
   ```
2. Buat kunci rahasia produksi (`JWT_SECRET`) minimal 64 karakter dan atur domain CORS:
   ```bash
   export JWT_SECRET=$(node -e "console.log(require('crypto').randomBytes(48).toString('hex'))")
   cat <<EOF > .env
   JWT_SECRET=$JWT_SECRET
   CORS_ORIGIN=https://cibinuang.desa.id,https://desa-cibinuang-app.web.app
   ANDROID_APK_URL=https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk
   EOF
   ```
3. Jalankan container backend:
   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   curl http://127.0.0.1:8080/api/health
   ```
4. Pasang Caddy dan gunakan template `deploy/Caddyfile.example` agar `https://api.cibinuang.desa.id` mendapatkan sertifikat TLS/HTTPS otomatis.
5. **Wajib segera setelah server aktif**: Login ke Dashboard Admin menggunakan akun awal `admin`, buka tab **Profil, Lembaga & Backup → Ganti Kata Sandi**, dan ubah kata sandi default menjadi sandi produksi yang kuat.

#### Menggunakan Render.com atau Fly.io (Tanpa VPS)
- **Render.com**: Hubungkan repo GitHub `malikemperor09-dev/desa-cibinuang` → pilih **Blueprint** (`render.yaml` otomatis membuat Web Service Docker + Persistent Disk 2 GB + `JWT_SECRET` acak). Isi `CORS_ORIGIN` dengan URL frontend.
- **Fly.io**:
  ```bash
  cd backend
  fly launch --copy-config --no-deploy
  fly volumes create cibinuang_data --region sin --size 2
  fly secrets set JWT_SECRET=$(openssl rand -hex 48) CORS_ORIGIN=https://desa-cibinuang-app.web.app
  fly deploy
  ```

---

### B. Deploy Website Flutter Web Production (Firebase Hosting)
1. Buat atau pilih project di https://console.firebase.google.com (misal `desa-cibinuang-prod`), lalu sesuaikan `.firebaserc` atau gunakan flag `--project`.
2. Build Flutter Web mengarah ke URL HTTPS Backend Production (**tanpa `localhost`**):
   ```bash
   flutter build web --release --no-tree-shake-icons \
     --dart-define=API_BASE_URL=https://api.cibinuang.desa.id \
     --dart-define=ANDROID_APK_URL=https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk
   ```
3. Deploy ke Firebase Hosting:
   ```bash
   firebase deploy --only hosting --project <PROJECT_ID_FIREBASE_ANDA>
   ```

---

### C. Signing Key & Build APK Android Production
1. Buat keystore pribadi milik Pemerintah Desa Cibinuang (**JANGAN PERNAH di-commit ke GitHub**, sudah dilindungi di `.gitignore`):
   ```bash
   keytool -genkeypair -v -keystore android/app/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias cibinuang_release
   ```
2. Salin `android/key.properties.example` menjadi `android/key.properties` dan isi sandi keystore Anda.
3. Bangun APK Release Production dengan URL API HTTPS:
   ```bash
   flutter build apk --release --no-tree-shake-icons \
     --dart-define=API_BASE_URL=https://api.cibinuang.desa.id
   ```
4. Unggah `build/app/outputs/flutter-apk/app-release.apk` ke `backend/uploads/desa-cibinuang-release.apk` atau melalui GitHub Releases (otomatis dilakukan oleh `.github/workflows/deploy-production.yml`).

---

### D. Konfigurasi GitHub Actions Secrets & Variables (Otomasi CI/CD)
Buka **GitHub Repository → Settings → Secrets and variables → Actions**, lalu tambahkan:
- **Repository Variables**:
  - `PRODUCTION_API_URL`: URL HTTPS backend aktif (contoh: `https://api.cibinuang.desa.id`).
  - `FIREBASE_PROJECT_ID`: ID project Firebase Hosting milik desa.
- **Repository Secrets**:
  - `FIREBASE_SERVICE_ACCOUNT`: JSON Service Account dari Firebase Hosting.
  - `ANDROID_KEYSTORE_BASE64`: Hasil encode base64 file `upload-keystore.jks` (`base64 -w 0 upload-keystore.jks`).
  - `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

---

## 4. Prosedur Backup & Pemulihan Database (Disaster Recovery)

1. **Melalui Dashboard Admin (Online)**:
   - Login sebagai `admin` → buka tab **Profil, Lembaga & Backup** → klik **Buat Backup DB** → klik **Unduh** untuk menyimpan file `.db` ke komputer lokal Balai Desa.
2. **Melalui Terminal / Cron Harian di Server**:
   ```bash
   cd backend
   npm run backup
   ```
   File snapshot konsisten (`VACUUM INTO`) tersimpan di `backend/data/backups/`.
3. **Prosedur Pemulihan (Restore)**:
   Hentikan proses backend sementara, lalu jalankan:
   ```bash
   cd backend
   npm run restore -- ./data/backups/<nama-file-snapshot>.db
   ```
   Skrip otomatis membuat salinan pengaman `.pre_restore_*.bak`, membersihkan file `-wal`/`-shm`, memulihkan snapshot, dan menjalankan `PRAGMA integrity_check`.
