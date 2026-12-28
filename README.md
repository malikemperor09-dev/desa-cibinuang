# Sistem Informasi & Pelayanan Publik Terpadu — Pemerintah Desa Cibinuang

Platform multiplatform resmi **Pemerintah Desa Cibinuang** (Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat) berbasis **Flutter (Web & Android)** yang terintegrasi penuh dengan **Backend REST API (Node.js 22+ & SQLite)**.

## Fitur Utama
- **Identitas Desain Modern Natural Government**: Tipografi editorial *Plus Jakarta Sans* & *Inter*, palet warna *Forest Green*, *Sage Green*, *Warm Sand*, dan *Cream*, dilengkapi animasi *Scroll Reveal* dan *Parallax* ringan dengan dukungan *Reduced Motion*.
- **Dynamic Weather Experience**: Integrasi cuaca aktual Desa Cibinuang melalui Open-Meteo API lengkap dengan adaptasi atmosfer visual pada Hero Section.
- **Katalog UMKM Desa Cibinuang**: Etalase produk unggulan warga dan binaan KWT/BUMDes Masagi dengan *horizontal scrolling* terisolasi dan interaksi *3D perspective tilt*.
- **Privacy-by-Design (Layanan Surat & Pengaduan Warga)**: Daftar laporan masyarakat bersifat rahasia dan tidak diekspos ke publik. Warga memantau berkas secara privat melalui **Kode Referensi Unik** (`CBN-SRT-...` / `CBN-ADU-...`) dan **6-Digit PIN Pelacakan**.
- **Sistem QR Code Absensi Perangkat Desa**:
  - Pembuatan sesi QR oleh Administrator dengan durasi **8–12 jam** (waktu server) dan **rotasi token HMAC-SHA256 otomatis setiap 60 detik** (*anti-screenshot*).
  - Pemindai kamera QR (`mobile_scanner`) untuk perangkat desa di Android & Web, berdampingan dengan metode presensi GPS + Swafoto.
  - Rekapitulasi kehadiran harian & bulanan, pengelolaan status **Izin / Sakit / Cuti / Dinas Luar**, serta **Export CSV**.
- **CRUD Struktur Pemerintahan di AdminFull**: Pengelolaan perangkat desa (foto profil, jabatan, tingkatan SOTK, urutan tampil, status aktif/nonaktif) yang langsung tersinkronisasi ke halaman publik Pemerintahan Desa.
- **Unduhan Aplikasi Android di Footer**: Menyediakan tautan unduh APK Release resmi beserta panduan instalasi dan peringatan keamanan.

## Struktur Proyek
- `lib/` — Kode sumber Flutter Web & Android (`screens/`, `widgets/`, `services/`, `theme/`, `config/`).
- `backend/` — Server REST API Node.js (`node:http`, `node:sqlite`, `node:crypto`), migrasi otomatis database, autentikasi JWT, proteksi dokumen privat, RBAC, dan `Dockerfile` produksi.

## Menjalankan Backend
```bash
cd backend
cp .env.example .env   # sesuaikan JWT_SECRET & CORS_ORIGIN pada server produksi
npm start              # berjalan di http://localhost:3000 untuk pengembangan lokal
```

Menjalankan pengujian API & keamanan backend:
```bash
cd backend
npm test
```

## Akun Pengujian Internal
| Role | Username | Password | Hak Akses |
|------|----------|----------|-----------|
| Administrator Desa | `admin` | `admin123` | Akses penuh (CRUD Pemerintahan, Kelola Sesi QR, Rekap & Izin, Surat, Pengaduan, Berita, Agenda) |
| Sekretaris Desa | `perangkat` | `123456` | Scan QR / GPS Absensi, tindak lanjut status surat & pengaduan, berita, agenda |
| Kaur Keuangan | `kaur_keuangan` | `123456` | Scan QR / GPS Absensi & akses perangkat desa |

## Menjalankan & Membangun Flutter (Web & Android)
```bash
flutter pub get
flutter analyze
flutter test
```

Pengembangan lokal di Chrome:
```bash
flutter run -d chrome
```

Build produksi dengan URL backend HTTPS online (tanpa `localhost`):
```bash
flutter build web --release --no-tree-shake-icons --dart-define=API_BASE_URL=https://api.cibinuang.desa.id
flutter build apk --release --no-tree-shake-icons --dart-define=API_BASE_URL=https://api.cibinuang.desa.id
```
