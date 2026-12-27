# Backend API — Desa Cibinuang App

REST API backend untuk aplikasi **Desa Cibinuang** menggunakan **Node.js 22+** (`node:http`, `node:sqlite`, `node:crypto`) — **tanpa dependensi eksternal** sehingga langsung jalan tanpa `npm install` yang berat.

## Fitur Backend
- **Database SQLite** (`data/desa_cibinuang.db`) otomatis dibuat & di-seed saat server pertama kali dijalankan.
- **Autentikasi JWT** (`HS256`) + hashing password `scrypt` dengan salt acak per user.
- **Upload Foto Validasi Ketat** untuk bukti pengaduan warga & selfie absensi perangkat desa (mendukung JSON `foto_base64` maupun `multipart/form-data`, validasi magic byte JPG/PNG/WEBP/GIF, batas ukuran 5MB).
- **Verifikasi Lokasi GPS (Haversine)** sisi server terhadap koordinat Balai Desa Cibinuang.
- **Perlindungan Data Publik**: NIK pemohon surat disamarkan (`3208**********01`) untuk akses publik, dan hanya terlihat penuh oleh akun perangkat/admin yang sudah login.
- **Role-Based Access Control (RBAC)**: role `perangkat` dan `admin`.

## Akun Demo (Hasil Seed Otomatis)
| Role | Username | Password | Nama |
|------|----------|----------|------|
| Perangkat Desa | `perangkat` | `123456` | Asep Hendra, S.IP (Sekretaris Desa) |
| Admin Desa | `admin` | `admin123` | Drs. H. Mulyadi (Kepala Desa) |

## Cara Menjalankan

1. **Prasyarat**: Node.js `>= 22.5.0`
2. *(Opsional)* Salin konfigurasi environment:
   ```bash
   cp .env.example .env
   ```
   Ganti `JWT_SECRET` di `.env` jika dijalankan untuk produksi.
3. **Jalankan server**:
   ```bash
   cd backend
   npm start
   ```
   Server berjalan di `http://localhost:3000`.
4. **Jalankan mode development (auto-reload)**:
   ```bash
   npm run dev
   ```
5. **Jalankan pengujian otomatis**:
   ```bash
   npm test
   ```

## Daftar Endpoint REST API

### Publik
| Method | Endpoint | Keterangan |
|--------|----------|------------|
| `GET` | `/api/health` | Status server |
| `GET` | `/api/profil` | Profil desa, sejarah, visi misi, batas wilayah & statistik |
| `GET` | `/api/pemerintahan` | Daftar struktur aparatur pemerintahan desa |
| `GET` | `/api/lembaga` | Daftar lembaga desa & struktur pengurus |
| `GET` | `/api/lembaga/:id` | Detail lembaga desa |
| `GET` | `/api/berita?limit=3&q=...` | Daftar berita desa |
| `GET` | `/api/berita/:id` | Detail berita desa |
| `GET` | `/api/agenda` | Daftar agenda & pengumuman desa |
| `GET` | `/api/jenis-surat` | Daftar jenis layanan surat |
| `GET` | `/api/surat?kode=...&status=...` | Status pengajuan surat (NIK disamarkan untuk publik) |
| `GET` | `/api/surat/:kode` | Lacak 1 pengajuan surat berdasarkan kode atau ID |
| `POST` | `/api/surat` | Kirim pengajuan surat baru |
| `GET` | `/api/pengaduan?kode=...&status=...` | Daftar pengaduan warga |
| `GET` | `/api/pengaduan/:kode` | Detail pengaduan warga |
| `POST` | `/api/pengaduan` | Kirim pengaduan warga (+ upload foto opsional) |
| `GET` | `/uploads/:filename` | Akses file gambar hasil upload |

### Autentikasi & Absensi Perangkat Desa
| Method | Endpoint | Auth | Keterangan |
|--------|----------|------|------------|
| `POST` | `/api/auth/login` | Publik | Login perangkat/admin, mengembalikan JWT token |
| `GET` | `/api/auth/me` | Bearer | Data user yang sedang login |
| `POST` | `/api/absensi/verify-location` | Bearer | Cek jarak GPS terhadap radius Balai Desa |
| `POST` | `/api/absensi` | Bearer | Submit absen `MASUK`/`PULANG` (+ selfie & GPS) |
| `GET` | `/api/absensi` | Bearer | Riwayat absensi (admin melihat semua perangkat) |

### Manajemen Admin / Perangkat
| Method | Endpoint | Role | Keterangan |
|--------|----------|------|------------|
| `GET` | `/api/admin/dashboard` | perangkat/admin | Ringkasan jumlah surat, pengaduan, berita, absensi |
| `PATCH` | `/api/admin/surat/:id/status` | perangkat/admin | Ubah status pengajuan surat |
| `DELETE` | `/api/admin/surat/:id` | admin | Hapus pengajuan surat |
| `PATCH` | `/api/admin/pengaduan/:id/status` | perangkat/admin | Ubah status & tanggapan pengaduan |
| `DELETE` | `/api/admin/pengaduan/:id` | admin | Hapus pengaduan & file fotonya |
| `POST` / `PUT` | `/api/admin/berita` (`/:id`) | perangkat/admin | Tambah / ubah berita |
| `DELETE` | `/api/admin/berita/:id` | admin | Hapus berita |
| `POST` / `PUT` | `/api/admin/agenda` (`/:id`) | perangkat/admin | Tambah / ubah agenda |
| `DELETE` | `/api/admin/agenda/:id` | admin | Hapus agenda |
| `PUT` | `/api/admin/profil` | admin | Perbarui profil & statistik desa |
| `POST` / `PUT` / `DELETE` | `/api/admin/pemerintahan` (`/:id`) | admin | Kelola aparatur pemerintahan |
| `POST` / `PUT` / `DELETE` | `/api/admin/lembaga` (`/:id`) | admin | Kelola lembaga desa |

## Menghubungkan dari Flutter
- **Web / Desktop Linux / macOS / Windows** (default): `http://localhost:3000`
- **Android Emulator**:
  ```bash
  flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
  ```
- **Perangkat Android fisik / Produksi**:
  ```bash
  flutter run --dart-define=API_BASE_URL=http://<IP_KOMPUTER_ATAU_DOMAIN>:3000
  ```

## Contoh `curl`
```bash
# Login perangkat desa
curl -X POST http://localhost:3000/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"perangkat","password":"123456"}'

# Ajukan surat domisili
curl -X POST http://localhost:3000/api/surat \
  -H "Content-Type: application/json" \
  -d '{"jenis_surat":"Surat Keterangan Domisili","nama_lengkap":"Ahmad","nik":"3208011205900099","no_wa":"081234567890","keperluan":"Administrasi Bank"}'
```
