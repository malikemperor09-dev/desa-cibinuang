# Desa Cibinuang App

Sistem Informasi dan Pelayanan Publik Pemerintah Desa Cibinuang (Flutter Web & Mobile) lengkap dengan **Backend REST API (Node.js 22+ & SQLite)** dan **Dashboard Admin**.

## Struktur Proyek
- `lib/` — Aplikasi Flutter (Beranda, Profil Desa, Pemerintahan, Lembaga Desa, Layanan Mandiri, Berita, Portal Warga, Peta Desa, Absensi Perangkat, dan **Dashboard Admin**).
- `backend/` — REST API tanpa dependensi eksternal menggunakan `node:http`, `node:sqlite`, dan `node:crypto` (JWT auth, upload foto tervalidasi, verifikasi GPS Haversine, RBAC).

## Menjalankan Backend
```bash
cd backend
cp .env.example .env   # opsional, ganti JWT_SECRET di produksi
npm start              # berjalan di http://localhost:3000
```
Dokumentasi lengkap endpoint API tersedia di [backend/README.md](backend/README.md).

Pengujian backend:
```bash
cd backend
npm test
```

## Akun Demo
| Role | Username | Password |
|------|----------|----------|
| Admin Desa (akses penuh) | `admin` | `admin123` |
| Perangkat Desa | `perangkat` | `123456` |

## Menjalankan Flutter App
```bash
flutter pub get
flutter run -d chrome
```
Untuk Android Emulator:
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```
