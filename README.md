<div align="center">

<img src="assets/images/logo_kabupaten_kuningan.png" alt="Lambang Kabupaten Kuningan — Pemerintah Desa Cibinuang" width="112" />

# Website Desa Cibinuang

**Sistem Informasi dan Pelayanan Publik Terpadu Pemerintah Desa Cibinuang**  
Kecamatan Kuningan, Kabupaten Kuningan, Provinsi Jawa Barat

[![Status Production](https://img.shields.io/badge/Status-Production%20Active-173F35?style=flat-square)](https://desa-cibinuang-resmi.web.app)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.6-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13.5-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-Edge%20Functions%20%26%20PostgreSQL%2017-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](https://supabase.com)
[![Node.js](https://img.shields.io/badge/Node.js-22.5%2B%20%7C%2024%20LTS-339933?style=flat-square&logo=nodedotjs&logoColor=white)](https://nodejs.org)
[![Firebase Hosting](https://img.shields.io/badge/Firebase%20Hosting-HTTPS-FFCA28?style=flat-square&logo=firebase&logoColor=black)](https://desa-cibinuang-resmi.web.app)
[![Android APK](https://img.shields.io/badge/Android%20APK-v1.0.0-3DDC84?style=flat-square&logo=android&logoColor=white)](#android-application)

[**Kunjungi Website Resmi**](https://desa-cibinuang-resmi.web.app) · [**Unduh Aplikasi Android (APK)**](#download-apk) · [**Spesifikasi Teknis**](#technical-specifications) · [**Panduan Deployment**](./DEPLOYMENT.md)

</div>

---

## Daftar Isi

- [Tentang Proyek (About Project)](#about-project)
- [Gambaran Halaman Website (Website Overview)](#website-overview)
- [Fitur Utama (Main Features)](#main-features)
  - [Fitur Layanan Publik](#1-fitur-publik-masyarakat--pengunjung)
  - [Fitur Pengelolaan Internal & Administrator](#2-fitur-internal-administrator--perangkat-desa)
- [Android Application](#android-application)
  - [Download APK](#download-apk)
  - [Installation Guide](#installation-guide)
- [Spesifikasi Teknis (Technical Specifications)](#technical-specifications)
- [Peran Pengguna & Hak Akses (User Roles)](#user-roles)
- [Antarmuka & Pengalaman Pengguna (UI/UX)](#user-interface--experience)
- [Struktur Proyek (Project Structure)](#project-structure)
- [Keamanan & Pengelolaan Data (Security & Data Management)](#security--data-management)
- [Pengujian & Jaminan Kualitas (Testing & Quality Assurance)](#testing--quality-assurance)
- [Teknologi & Pendekatan Pengembangan (Development & Technology)](#development--technology)
- [Rencana Pengembangan Lanjutan (Future Development)](#future-development)
- [Kredit Proyek (Project Credits)](#project-credits)

---

## About Project

**Website Desa Cibinuang** merupakan portal digital resmi **Pemerintah Desa Cibinuang**, Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat. Platform ini dibangun dari satu basis kode (*single codebase*) yang melayani masyarakat melalui **Aplikasi Web Modern** sekaligus **Aplikasi Perangkat Bergerak (Android)** yang terhubung ke basis data produksi secara *real-time*.

### Tujuan Digitalisasi Desa
1. **Keterbukaan Informasi Publik**: Menyajikan profil wilayah, sejarah desa, visi-misi pembangunan, susunan organisasi tata kerja (SOTK), lembaga kemasyarakatan, berita kegiatan, serta agenda desa secara terpusat dan mutakhir.
2. **Kemudahan Pelayanan Administrasi Warga**: Memfasilitasi permohonan surat pengantar/keterangan secara daring tanpa mengharuskan warga menunggu lama di loket awal, lengkap dengan kode pelacakan status berkas.
3. **Saluran Aspirasi & Pengaduan Berbasis Privasi**: Menyediakan ruang penyampaian laporan warga yang menerapkan prinsip *Privacy-by-Design*, sehingga identitas pelapor dan isi pengaduan tetap terlindungi dari akses publik terbuka.
4. **Pemberdayaan Ekonomi Lokal**: Mempromosikan produk usaha mikro, kecil, dan menengah (UMKM) masyarakat desa, Kelompok Wanita Tani (KWT), serta mitra BUMDes Masagi melalui katalog digital interaktif.
5. **Modernisasi Tata Kelola Internal**: Mendukung kedisiplinan kerja aparatur desa melalui sistem presensi berbasis **QR Code Permanen Unik per Perangkat Desa** dengan masa sesi kerja terukur dan validasi koordinat GPS Balai Desa.

---

## Website Overview

Seluruh halaman dan modul di bawah ini telah diimplementasikan secara penuh dan terintegrasi langsung dengan REST API serta database:

| Halaman / Bagian | Rute & Komponen Utama | Uraian Implementasi Aktual |
| :--- | :--- | :--- |
| **Beranda Utama** | `HomeScreen` | Menampilkan *Hero Section* adaptif cuaca Desa Cibinuang, akses cepat layanan warga, panel cuaca aktual, rilis berita terbaru, katalog UMKM *horizontal scrolling*, ringkasan profil & statistik desa, galeri dokumentasi kegiatan, cuplikan struktur pemerintahan & lembaga, peta lokasi desa, serta *footer* resmi. |
| **Profil Desa, Sejarah, Visi & Misi** | `ProfilDesaScreen` | Memuat sejarah asal-usul Desa Cibinuang ("Ci" & "Binuang"), pernyataan Visi, butir-butir Misi pemerintahan desa, informasi kontak resmi Balai Desa, serta batas administratif wilayah (Utara, Selatan, Barat, Timur). |
| **Informasi Wilayah & Demografi** | `ProfilDesaScreen` & `InfoSection` | Menampilkan indikator statistik desa dari database (jumlah penduduk, luas wilayah 352,67 Ha, jumlah kepala keluarga, kepadatan penduduk, pembagian 5 dusun, serta kelembagaan RT/RW). |
| **Struktur Pemerintahan Desa** | `PemerintahanScreen` | Menyajikan bagan hierarki SOTK 3 tingkat: Kepala Desa (*top*), Sekretaris Desa (*mid*), serta Kepala Urusan & Kepala Seksi (*sub*) lengkap dengan foto aparatur, jabatan, dan deskripsi tugas yang tersinkronisasi otomatis dengan pengelolaan admin. |
| **Lembaga Kemasyarakatan** | `LembagaDesaScreen` & `LembagaDetailScreen` | Menampilkan daftar lembaga desa (PKK, LINMAS, Karang Taruna, BUMDes Masagi) beserta halaman rincian profil lembaga, pimpinan, dan susunan pengurus. |
| **Berita & Pengumuman** | `BeritaScreen` | Menyajikan daftar artikel warta desa dan pengumuman resmi dengan pencari/pembaca artikel lengkap dalam dialog bacaan terfokus serta tampilan foto dokumentasi internal. |
| **Galeri Dokumentasi** | `VillageGallerySection` & `DesaImage` | Menampilkan koleksi foto dokumentasi desa dengan penyaring kategori (*Kegiatan desa*, *Pemerintahan desa*, *Pelayanan masyarakat*, *Infrastruktur*, *Potensi desa*, *UMKM*, *Lingkungan desa*, *Dokumentasi kegiatan*) dan fitur perbesaran gambar (*zoomable lightbox*) langsung di dalam aplikasi. |
| **Layanan Pengajuan Surat** | `LayananScreen` | Formulir pengajuan surat masyarakat (seperti Surat Keterangan Domisili, Surat Keterangan Usaha/SKU, dan Surat Keterangan Tidak Mampu/SKTM) dengan validasi NIK 16 digit dan penerbitan Kode Referensi + PIN Pelacakan. |
| **Portal Warga & Pengaduan** | `PortalWargaScreen` | Memuat jadwal agenda kegiatan warga, formulir pengiriman pengaduan masyarakat (mendukung lampiran foto bukti), serta fitur **Lacak Pengaduan / Permohonan Surat** secara privat. |
| **Peta & Batas Wilayah** | `PetaDesaScreen` | Peta interaktif berbasis `flutter_map` (OpenStreetMap) yang menandai titik koordinat Balai Desa Cibinuang (`-6.9978426, 108.4732955`) beserta informasi batas wilayah desa. |
| **Presensi Perangkat Desa** | `AbsensiScreen` | Portal khusus perangkat desa terautentikasi untuk melakukan presensi menggunakan pemindai kamera **QR Permanen** (sesi kerja 12 jam) maupun verifikasi radius lokasi GPS Balai Desa + swafoto. |
| **Dashboard Administrator** | `AdminDashboardScreen` | Pusat kendali 10 modul pengelolaan operasional pemerintahan desa dengan tata letak responsif (*Sidebar Rail* pada desktop dan *Tab Selector* pada perangkat mobile). |

---

## Main Features

### 1. Fitur Publik (Masyarakat & Pengunjung)
- **Dynamic Weather Experience**: Mengambil data meteorologi aktual titik koordinat Desa Cibinuang dari **Open-Meteo API** (temperatur, kondisi cuaca, kelembapan, kecepatan angin, peluang/intensitas curah hujan, dan waktu pembaruan), disertai penyesuaian atmosfer visual secara halus pada area *Hero* (cerah, berawan, hujan, hujan lebat, dan malam hari).
- **Katalog UMKM Horizontal Interaktif**: Etalase produk lokal warga dengan penggeseran horizontal (*swipe*, *drag*, tombol navigasi desktop, dan indikator posisi *scroll*), kartu interaktif dengan efek kedalaman terukur, serta dialog rincian pelaku usaha, lokasi dusun, dan informasi pemesanan.
- **Permohonan Surat Administrasi Daring**: Pengiriman permohonan surat berbasis katalog jenis surat aktif di database, menghasilkan nomor referensi unik berformat `CBN-SRT-YYYY-XXXXXXXX` beserta PIN verifikasi 6 digit.
- **Pengaduan Masyarakat Berprivasi Tinggi**: Pengiriman aspirasi atau laporan infrastruktur dengan dukungan unggah foto bukti yang disimpan di *private storage*; laporan warga lain tidak ditampilkan secara terbuka pada halaman publik.
- **Pelacakan Berkas & Laporan Privat**: Pencarian perkembangan status permohonan surat maupun pengaduan menggunakan kombinasi **Kode Referensi + PIN 6 Digit**, menampilkan riwayat tahapan pemrosesan dan tanggapan resmi pemerintah desa tanpa membuka data pribadi sensitif (NIK/nomor telepon).
- **Penampil Foto In-App (*Lightbox*)**: Seluruh foto berita, galeri, struktur perangkat, dan katalog UMKM dibuka menggunakan dialog *zoom* (`InteractiveViewer`) di dalam aplikasi tanpa memindahkan pengguna ke tab peramban eksternal.

### 2. Fitur Internal (Administrator & Perangkat Desa)
- **Manajemen Permohonan Surat**: Peninjauan berkas masuk, pembaruan status (*Proses*, *Siap*, *Selesai*, *Ditolak*), pencatatan keterangan petugas untuk pemohon, dan penghapusan data tidak valid.
- **Manajemen Tindak Lanjut Pengaduan**: Pemeriksaan laporan warga beserta foto bukti privat, pembaruan status penanganan (*Diproses*, *Ditindaklanjuti*, *Selesai*), dan penulisan tanggapan resmi desa.
- **CRUD Struktur Pemerintahan Desa (SOTK)**: Pengelolaan daftar aparatur desa meliputi nama, jabatan, tingkatan organisasi (*top*, *mid*, *sub*), foto profil dengan pratinjau, deskripsi tugas, kontak, nomor urutan tampil, pengaturan status aktif/nonaktif, pencarian nama, serta filter tingkatan.
- **Manajemen QR Permanen Perangkat Desa & Sesi Kerja 12 Jam**:
  - Penerbitan **1 QR Code unik permanen** per perangkat desa (`CBNSTF.<qr_uid>.<random_secret>`) yang tidak berubah setiap hari; dapat dibuat satuan, pilihan tertentu, atau massal seluruh perangkat sekaligus.
  - Pratinjau kartu QR resmi berlogo Kabupaten Kuningan, unduh kartu **PNG** resolusi tinggi (720×880 px), unduh seluruh kartu QR dalam satu arsip **`.zip`**, cetak lembar kartu QR, pengaktifan/penonaktifan QR, serta pencabutan (*revoke* & *regenerate*) apabila kartu hilang.
  - Aturan **Sesi Kerja 12 Jam** berbasis waktu server: masa kedaluwarsa berlaku pada sesi kerja (`absensi_sesi_kerja`), mencegah presensi ganda selama sesi aktif, dan mengizinkan QR permanen yang sama dipindai kembali setelah sesi 12 jam berakhir.
- **Rekapitulasi Kehadiran & Ekspor CSV**: Rekap kehadiran harian dan bulanan seluruh perangkat desa dengan pencarian, filter tanggal/bulan, pengelolaan status administratif (*Hadir*, *Terlambat*, *Izin*, *Sakit*, *Cuti*, *Dinas Luar*, *Libur*), serta pengunduhan laporan `.csv`.
- **Manajemen Foto / Galeri Desa**: Unggah, pratinjau, pembaruan metadata, penggantian, dan penghapusan foto dokumentasi desa dengan pengaturan kategori, urutan tampil, penanda foto unggulan, serta penempatan dinamis (*Hero Beranda*, *Profil Desa*, *Berita Utama*, atau *Galeri Publik*).
- **Manajemen Katalog UMKM, Berita & Agenda**: Operasi CRUD lengkap untuk produk UMKM desa, publikasi berita/draf artikel (mendukung unggah foto baru atau pemilihan langsung dari Galeri Desa), dan jadwal agenda kegiatan masyarakat.
- **Pengelolaan Profil, Lembaga & Cadangan Database (*Backup*)**: Pembaruan teks profil/visi-misi/kontak desa, CRUD lembaga kemasyarakatan, penggantian kata sandi akun aparatur, serta pembuatan dan pengunduhan *snapshot backup* database dari dashboard.

---

## Android Application

Selain dapat diakses melalui peramban web, sistem ini menyediakan **Aplikasi Android Resmi Desa Cibinuang** agar warga serta perangkat desa dapat mengakses informasi publik, layanan surat/pengaduan, pemindai kamera QR presensi, dan verifikasi GPS secara optimal dari ponsel pintar.

![Android App](https://img.shields.io/badge/Platform-Android%207.0%2B%20(API%2024)-3DDC84?style=flat-square&logo=android&logoColor=white)
![APK Release](https://img.shields.io/badge/Package-Signed%20Release%20APK-173F35?style=flat-square)
![Version](https://img.shields.io/badge/Version-1.0.0%20(Build%201)-D4AD70?style=flat-square)

### Download APK

| Informasi Rilis | Detail Aktual |
| :--- | :--- |
| **Nama Aplikasi** | **Desa Cibinuang** (`com.desacibinuang.desa_cibinuang_app`) |
| **Versi Rilis** | `v1.0.0` (`versionCode: 1`, Tag Rilis: `v1.0.0-latest`) |
| **Format Paket** | Android Package (`.apk` — *Signed Production Release*) |
| **Ukuran File** | **70,01 MB** (`73.408.266 bytes`) |
| **Pembaruan Terakhir** | 29 Desember 2026 |
| **Minimum Android** | **Android 7.0 Nougat** (`minSdkVersion 24`, `targetSdkVersion 36`) |
| **Arsitektur Didukung** | `arm64-v8a`, `armeabi-v7a`, `x86_64` |
| **Izin Perangkat** | Internet, Kamera (pemindai QR & dokumentasi), Lokasi GPS (presensi radius Balai Desa) |

> **Tautan Unduhan Resmi (Publik — Tanpa Login):**  
> - **Unduh Langsung File APK**: [**Desa-Cibinuang-v1.0.0.apk**](https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk)  
> - **Halaman GitHub Releases**: [**Lihat Rilis v1.0.0-latest di GitHub**](https://github.com/malikemperor09-dev/desa-cibinuang/releases/tag/v1.0.0-latest)  
> *(Tautan unduhan ini juga tersedia secara terintegrasi pada bagian **Footer** website resmi).*

### Installation Guide

1. **Unduh File APK**: Ketuk tautan [**Desa-Cibinuang-v1.0.0.apk**](https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk) menggunakan perangkat Android Anda hingga pengunduhan selesai.
2. **Buka File Paket**: Buka file `Desa-Cibinuang-v1.0.0.apk` melalui panel notifikasi unduhan atau aplikasi *File Manager*.
3. **Konfirmasi Izin Instalasi**: Apabila sistem Android menampilkan peringatan pemasangan dari peramban, pilih **Setelan / Pengaturan** lalu aktifkan opsi **Izinkan dari sumber ini** (*Allow from this source*).
4. **Jalankan Instalasi**: Ketuk tombol **Instal** (*Install*) dan tunggu hingga proses pemasangan selesai.
5. **Mulai Gunakan Aplikasi**: Ketuk **Buka** (*Open*) untuk mengakses layanan informasi publik dan portal Desa Cibinuang. Berikan izin kamera atau lokasi ketika diminta saat menggunakan fitur pemindai QR presensi.

---

## Technical Specifications

| Komponen | Spesifikasi Berdasarkan Source Code |
| :--- | :--- |
| **Project** | Website Desa Cibinuang (*Sistem Informasi dan Pelayanan Publik Terpadu*) |
| **Platform** | Web Application (HTTPS SPA) & Android Native Application (`.apk`) |
| **Frontend** | Flutter Web & Flutter Mobile (`Material 3` dengan sistem tema kustom `AppTheme`) |
| **Backend** | Dual-Runtime Kompatibel: **Supabase Edge Functions** (Deno TypeScript — *Production Cloud*) & **Node.js REST API** (`node:http` — *Self-Hosted / Local Server*) |
| **Programming Language** | Dart `^3.0.0` (SDK `3.13.5`), TypeScript (Deno Edge Function), JavaScript (Node.js `>=22.5.0`), Kotlin (Android Native Channel), SQL |
| **Framework** | Flutter `3.47.6` (Stable) |
| **Database** | **PostgreSQL 17** dengan *Row Level Security* (Production — Supabase) & **SQLite** (`node:sqlite` dengan *WAL Mode* — Local/Docker) |
| **File & Media Storage** | Supabase Storage (`cibinuang-public` & `cibinuang-private`) / Penyimpanan tervalidasi `/uploads` |
| **Architecture** | *Client–Server RESTful Architecture* dengan pemisahan lapisan UI (`screens/`, `widgets/`), layanan komunikasi data (`services/`), konfigurasi *compile-time* (`--dart-define`), dan API *stateless* |
| **Authentication** | Token **JWT HMAC-SHA256** dengan pengacakan kata sandi **PBKDF2-SHA256** (100.000 iterasi) / `scrypt` serta otorisasi berbasis peran (*Role-Based Access Control*) |
| **UI Framework & Packages** | Flutter Material 3, `google_fonts` (*Plus Jakarta Sans* & *Inter*), `flutter_map` + `latlong2`, `mobile_scanner` (+ `jsQR` Web), `qr_flutter`, `image_picker`, encoder PKZIP murni (`ZipBuilder`) |
| **Responsive Design** | Adaptif 3 kelas layar (*Desktop* `>= 1024px`, *Tablet* `640–1023px`, *Mobile* `< 640px`) menggunakan `LayoutBuilder`, `MediaQuery`, `SafeArea`, dan komponen bebas *horizontal overflow* |

---

## User Roles

Sistem memisahkan hak akses pengguna secara tegas baik pada antarmuka aplikasi maupun validasi otorisasi di sisi server (backend):

| Peran Pengguna | Cakupan Hak Akses dalam Sistem |
| :--- | :--- |
| **Pengunjung / Masyarakat Umum** | Mengakses seluruh informasi publik desa (beranda, cuaca, profil, SOTK, lembaga, berita, agenda, galeri, katalog UMKM, peta desa), mengajukan permohonan surat, mengirim pengaduan warga, mengunduh aplikasi Android, serta melacak status surat/pengaduan miliknya menggunakan Kode Referensi & PIN 6 digit. |
| **Perangkat Desa (Operator / Aparatur)** | Masuk menggunakan akun aparatur resmi untuk memindai QR Permanen miliknya sendiri pada modul presensi (sesi kerja 12 jam), melakukan presensi GPS + swafoto di area Balai Desa, melihat riwayat kehadiran pribadi, menindaklanjuti status permohonan surat dan pengaduan masyarakat, serta mengelola publikasi berita, agenda, dan UMKM sesuai kewenangan operasional. |
| **Administrator Desa** | Memiliki hak akses penuh atas seluruh modul perangkat desa ditambah kewenangan eksklusif (`requireAdmin` / RBAC `admin`): CRUD Struktur Pemerintahan Desa, Manajemen QR Permanen seluruh perangkat desa (penerbitan massal, penonaktifan, pencabutan, pengaturan jam sesi kerja, ekspor PNG/ZIP, rekap kehadiran & penetapan status izin/cuti/dinas), Manajemen Foto/Galeri Desa, pembaruan Profil & Lembaga Desa, penghapusan arsip sensitif, serta pembuatan dan pengunduhan *backup* database. |

*(Catatan keamanan: Kredensial akun internal dikelola secara tertutup oleh Pemerintah Desa Cibinuang dan tidak dicantumkan pada dokumentasi publik).*

---

## User Interface & Experience

### Konsep Desain: *Modern Natural Government*
Identitas visual dirancang khusus untuk mencerminkan karakter Desa Cibinuang yang asri di kaki Kabupaten Kuningan sekaligus berwibawa sebagai institusi pemerintahan resmi:
- **Identitas Lambang Resmi**: Menggunakan lambang resmi Kabupaten Kuningan secara proporsional pada *Navbar*, *Drawer* navigasi mobile, *Footer*, *Favicon* peramban, kartu QR perangkat desa, dan ikon peluncur aplikasi Android.
- **Palet Warna Terkurasi**: Mengombinasikan *Forest Green* (`#173F35`) sebagai warna otoritas utama, *Sage Green* (`#E9F0E9`) untuk penanda seksi lembut, *Warm Sand* (`#D4AD70`) sebagai aksen penegas hierarki, serta *Cream* (`#F8F7F2`) dan *White* (`#FFFFFF`) untuk kenyamanan baca jangka panjang.
- **Hierarki Tipografi Editorial**: Memadukan maksimal dua keluarga huruf—**Plus Jakarta Sans** untuk judul/kepala bagian dan **Inter** untuk teks isi, label formulir, serta tabel data—dengan proporsi ukuran, ketebalan, dan tinggi baris yang konsisten di seluruh layar.

### Struktur Navigasi & Responsivitas Multi-Perangkat
- **Desktop & Layar Lebar**: Bilah informasi atas (*Top Utility Bar* dengan indikator cuaca langsung dan kontak desa), *Sticky Horizontal Navbar* dengan menu *dropdown* layanan warga, tata letak *grid* asimetris yang proporsional, serta *Sidebar Rail* pada Dashboard Administrator.
- **Smartphone & Tablet**: *Bottom Quick Navigation Bar* yang mudah dijangkau ibu jari pada perangkat mobile, *Slide-out Navigation Drawer* terkelompok, transformasi tabel data administrator menjadi kartu daftar responsif (*mobile cards*), serta penggeseran horizontal terisolasi pada katalog UMKM tanpa menyebabkan halaman melebar ke samping.
- **Interaksi & Aksesibilitas**: Dilengkapi animasi *Scroll Reveal* bertahap, efek *parallax* ringan pada *Hero*, serta penghormatan otomatis terhadap preferensi sistem **Reduced Motion** (`MediaQuery.disableAnimationsOf`) bagi kenyamanan seluruh pengguna.

### Tangkapan Layar Website
> Tampilan langsung antarmuka terkini beserta pembaruan konten dinamis dari database dapat diakses setiap saat melalui portal produksi:  
> **[https://desa-cibinuang-resmi.web.app](https://desa-cibinuang-resmi.web.app)**

---

## Project Structure

```text
desa-cibinuang/
├── assets/
│   └── images/                      # Aset resmi lambang Kabupaten Kuningan (master, navbar, footer)
├── lib/
│   ├── main.dart                    # Titik masuk aplikasi Flutter & inisialisasi tema global
│   ├── config/
│   │   └── api_config.dart          # Konfigurasi endpoint API & URL rilis APK berbasis --dart-define
│   ├── theme/
│   │   └── app_theme.dart           # Sistem desain: palet warna, tipografi, radius, shadow, & dekorasi input
│   ├── screens/                     # 11 halaman utama aplikasi (Publik, Layanan Warga, Presensi, & Admin)
│   │   ├── home_screen.dart         # Halaman Beranda terpadu
│   │   ├── profil_desa_screen.dart  # Profil, sejarah, visi-misi, batas wilayah, & statistik demografi
│   │   ├── pemerintahan_screen.dart # Bagan hierarki SOTK Pemerintah Desa Cibinuang
│   │   ├── lembaga_desa_screen.dart # Daftar lembaga kemasyarakatan desa
│   │   ├── lembaga_detail_screen.dart # Halaman detail lembaga & susunan pengurus
│   │   ├── berita_screen.dart       # Warta desa & pembaca artikel lengkap
│   │   ├── layanan_screen.dart      # Pengajuan layanan surat administrasi warga
│   │   ├── portal_warga_screen.dart # Agenda warga, pengaduan privat, & pelacakan kode referensi
│   │   ├── peta_desa_screen.dart    # Peta wilayah interaktif Balai Desa Cibinuang
│   │   ├── absensi_screen.dart      # Pemindai QR Permanen (sesi 12 jam) & presensi GPS perangkat desa
│   │   └── admin_dashboard_screen.dart # Workspace utama Dashboard Administrator
│   ├── widgets/                     # Komponen UI modular & tab manajemen administrator
│   │   ├── app_scaffold.dart        # Kerangka halaman responsif, drawer mobile, & bottom quick-nav
│   │   ├── navbar.dart & footer.dart # Navigasi utama & footer dengan tombol unduh APK Android
│   │   ├── hero_section.dart        # Hero utama dengan adaptasi visual cuaca dinamis
│   │   ├── weather_widgets.dart     # Kartu informasi meteorologi & efek atmosfer cuaca
│   │   ├── umkm_catalog_section.dart # Katalog UMKM horizontal scrolling dengan interaksi kartu 3D halus
│   │   ├── village_gallery_section.dart # Seksi galeri dokumentasi desa dengan filter kategori
│   │   ├── desa_image.dart          # Komponen gambar terpusat dengan cache, fallback, & in-app lightbox
│   │   ├── admin_pemerintahan_tab.dart # Modul Admin: CRUD Struktur Pemerintahan Desa
│   │   ├── admin_qr_absensi_tab.dart # Modul Admin: Manajemen QR Permanen, unduh PNG/ZIP, & rekap presensi
│   │   ├── admin_galeri_tab.dart    # Modul Admin: Manajemen Foto / Galeri Desa
│   │   └── admin_umkm_sistem_tabs.dart # Modul Admin: CRUD UMKM, Lembaga, Profil Desa, & Backup DB
│   └── services/                    # Lapisan komunikasi API & abstraksi lintas-platform (Web vs IO)
│       ├── api_service.dart         # Klien HTTP REST API, manajemen sesi token, & pemetaan error
│       ├── weather_service.dart     # Integrasi Open-Meteo Weather API Desa Cibinuang
│       ├── camera_permission_*.dart # Preflight izin kamera Android MethodChannel & Web getUserMedia
│       ├── location_*.dart          # Akuisisi koordinat GPS nyata Android & Web W3C Geolocation
│       ├── file_export_*.dart       # Pengunduhan PNG/ZIP/CSV & pencetakan lembar QR internal
│       └── zip_builder.dart         # Encoder arsip PKZIP (.zip) murni dalam bahasa Dart
├── supabase/
│   ├── config.toml                  # Konfigurasi proyek Supabase CLI
│   ├── functions/api/index.ts       # Serverless REST API produksi (Deno Edge Function)
│   └── migrations/                  # Skema SQL PostgreSQL, kebijakan RLS, bucket Storage, & migrasi QR/Galeri
├── backend/
│   ├── src/                         # Server REST API Node.js mandiri (db.js, auth.js, routes.js, backup.js)
│   ├── test/api.test.js             # Suite pengujian integrasi endpoint API & keamanan RBAC/privasi
│   └── Dockerfile                   # Konfigurasi kontainer produksi untuk opsi self-hosted/VPS
├── android/                         # Konfigurasi native Android, Kotlin MainActivity, & adaptive launcher icons
├── web/                             # Shell HTML Flutter Web, integrasi jsQR, manifest PWA, & favicon Kuningan
├── test/
│   └── widget_test.dart             # Suite 37 pengujian widget & responsivitas (Desktop, Tablet, Mobile)
├── .github/workflows/
│   └── deploy-production.yml        # Pipeline CI/CD pengujian otomatis, keep-alive DB, & rilis APK Android
├── firebase.json                    # Konfigurasi hosting SPA, security headers, Permissions-Policy, & cache
└── DEPLOYMENT.md                    # Panduan teknis deployment infrastruktur produksi
```

---

## Security & Data Management

1. **Autentikasi & Otorisasi Berjenjang (RBAC)**: Kata sandi akun internal disimpan menggunakan algoritma satu arah (*salted cryptographic hashing* PBKDF2-SHA256 / `scrypt`). Setiap permintaan ke endpoint administrasi diverifikasi menggunakan tanda tangan token JWT di sisi server dengan pemisahan tegas antara hak akses `perangkat` dan `admin`.
2. **Privacy-by-Design pada Layanan Masyarakat**: Endpoint daftar keseluruhan permohonan surat (`GET /api/surat`) dan daftar pengaduan (`GET /api/pengaduan`) ditutup sepenuhnya dari akses publik tanpa token aparatur. Masyarakat melacak berkasnya melalui endpoint khusus (`POST /api/lacak`) yang memvalidasi kecocokan kode referensi acak kriptografis dan PIN 6 digit tanpa mengekspos NIK atau nomor telepon pemohon.
3. **Keamanan QR Permanen & Pencegahan Penyalahgunaan**: Isi QR perangkat desa hanya memuat pengenal acak (`CBNSTF.<qr_uid>.<secret>`) tanpa menyimpan NIK, kata sandi, atau token sesi login. Server memverifikasi bahwa akun yang memindai adalah pemilik sah QR tersebut (`QR_OWNER_MISMATCH` ditolak), menolak presensi ganda selama sesi kerja 12 jam masih berjalan, serta memungkinkan pencabutan instan oleh administrator.
4. **Validasi Input & Keamanan Unggah Berkas**: Server memvalidasi format data (seperti panjang NIK 16 digit, rentang durasi sesi, dan sanitasi parameter), memverifikasi *magic bytes* biner file gambar (PNG, JPEG, WebP) beserta batas ukuran unggahan, serta menerapkan *Rate Limiter* untuk mencegah percobaan *brute-force* pada login, pengiriman formulir, dan pelacakan PIN.
5. **Perlindungan Penyimpanan & Pencadangan (*Backup*)**:
   - Seluruh tabel PostgreSQL mengaktifkan **Row Level Security (RLS)**.
   - Dokumen publik (foto galeri, berita, perangkat, UMKM) dipisahkan dari dokumen privat (lampiran foto pengaduan warga dan swafoto presensi) yang hanya dapat diakses melalui verifikasi otorisasi API.
   - Tersedia mekanisme pembuatan dan pemulihan *snapshot* cadangan database baik melalui Dashboard Administrator maupun skrip CLI terstruktur.
   - Seluruh konfigurasi sensitif (*secret keys*, *signing keystore* Android, dan kredensial database) dikecualikan dari repositori melalui `.gitignore` dan dikelola menggunakan *Environment Variables* / *GitHub Encrypted Secrets*.

---

## Testing & Quality Assurance

Kualitas kode dan keandalan fungsi diverifikasi melalui rangkaian pengujian otomatis yang terdapat langsung di dalam repositori dan dijalankan pada pipeline CI GitHub Actions:

- **Analisis Statis Kode Flutter (`flutter analyze lib test`)**: Terverifikasi lulus bersih (**0 error, 0 warning, 0 lint issue**).
- **Suite Pengujian Integrasi & Keamanan Backend (`backend/test/api.test.js` — 10 Suite Lulus)**:
  - Pemeriksaan kesehatan API (`/api/health`) dan metadata rilis aplikasi (`/api/app-release`).
  - Validasi ketersediaan seluruh endpoint informasi publik desa.
  - Pengujian autentikasi login, penggantian kata sandi, dan penolakan kredensial tidak valid.
  - Pengujian *Privacy-by-Design* & pencegahan *Insecure Direct Object Reference* (IDOR) pada data surat serta pengaduan warga, termasuk proteksi akses foto pengaduan privat (`403` tanpa otorisasi).
  - Pengujian CRUD Struktur Pemerintahan Desa beserta sinkronisasi status aktif/nonaktif dengan halaman publik.
  - Pengujian **Manajemen Galeri Foto Desa** (unggah, pembaruan kategori/status, penghapusan, dan pembatasan RBAC admin).
  - Pengujian siklus penuh **QR Permanen Perangkat Desa & Sesi Kerja 12 Jam**: penerbitan QR massal, kekekalan token QR, penolakan pemindaian oleh perangkat desa lain (`403 QR_OWNER_MISMATCH`), pencegahan presensi ganda saat sesi aktif (`409 ALREADY_ATTENDED`), penonaktifan QR (`403 QR_DISABLED`), serta keberhasilan pemindaian ulang QR yang sama setelah masa sesi kerja 12 jam berakhir.
  - Pengujian presensi radius lokasi GPS Balai Desa, rekapitulasi harian/bulanan, ekspor CSV, CRUD UMKM, pembuatan *backup* database, *security headers*, dan *rate limiting* (`429`).
- **Suite Pengujian Widget & Responsivitas Flutter (`test/widget_test.dart` — 37 Pengujian Lulus)**:
  - Pengujian render seluruh **11 layar utama** pada tiga profil resolusi sekaligus: **Desktop** (`1280×800`), **Tablet** (`820×1024`), dan **Mobile** (`390×844`) tanpa *layout overflow*.
  - Pengujian interaksi geser horizontal & navigasi panah pada Katalog UMKM Desa Cibinuang.
  - Pengujian kepatuhan aksesibilitas *Reduced Motion*.
  - Pengujian ketiadaan kebocoran daftar laporan warga pada Portal Warga, tampilan seksi Galeri Desa, kehadiran seksi unduhan Android di *Footer*, serta validasi struktur biner arsip `.zip` (`ZipBuilder`).

---

## Development & Technology

Proyek ini dikembangkan dengan pendekatan **Unified Multiplatform Engineering**:
- **Satu Basis Kode Antarmuka (Flutter Web & Android)**: Memastikan konsistensi identitas visual, alur pelayanan warga, dan kemudahan pemeliharaan antara portal web desa dan aplikasi Android dengan pemisahan adaptor platform (`dart:io` dan `package:web`) untuk akses kamera, geolokasi GPS, serta ekspor berkas.
- **Kompatibilitas Backend Ganda (*Cloud Serverless & Self-Hosted*)**: Kontrak REST API dirancang seragam antara implementasi **Supabase Edge Functions + PostgreSQL** (untuk operasional *cloud* tanpa biaya server bulanan) dan **Node.js + SQLite** (untuk pengujian lokal terisolasi maupun deployment mandiri berbasis Docker pada infrastruktur server desa di masa mendatang).
- **Otomasi CI/CD (`.github/workflows/deploy-production.yml`)**: Setiap pembaruan pada cabang `main` secara otomatis menjalankan suite pengujian API backend, analisis statis dan *widget test* Flutter, penandatanganan serta publikasi artefak `Desa-Cibinuang-v1.0.0.apk` ke GitHub Releases, ditambah jadwal *keep-alive* berkala untuk menjaga kesiapan layanan database.

### Menjalankan Pengujian Secara Lokal (Pengembang)
```bash
# 1. Menjalankan pengujian integrasi & keamanan REST API lokal (Node.js >= 22.5)
cd backend
npm test

# 2. Menjalankan analisis statis & seluruh widget test multi-resolusi Flutter
flutter pub get
flutter analyze lib test
flutter test
```

---

## Future Development

Fitur-fitur berikut merupakan **rencana pengembangan potensial ke depan** (belum termasuk dalam rilis aktif saat ini dan dibedakan dari fitur yang telah berjalan di atas):

- **Integrasi Domain Resmi `.desa.id`**: Pengarahan nama domain kustom resmi Pemerintah Desa Cibinuang ke infrastruktur *hosting* produksi.
- **Notifikasi Status Layanan Otomatis**: Pengiriman pemberitahuan perubahan status permohonan surat atau tindak lanjut pengaduan melalui integrasi pesan WhatsApp resmi atau surat elektronik.
- **Tanda Tangan Elektronik (TTE) Tersertifikasi**: Integrasi dokumen surat keluar dengan sertifikat elektronik BSrE untuk penerbitan dokumen PDF resmi secara langsung.
- **Peta Tematik GIS Dusun & Potensi Lahan**: Penambahan lapisan poligon batas per dusun (5 dusun), titik lokasi pelaku UMKM, dan pemetaan fasilitas umum desa pada halaman Peta Desa.
- **Visualisasi Transparansi APBDes**: Modul grafik interaktif ringkasan realisasi Anggaran Pendapatan dan Belanja Desa tahunan untuk informasi publik masyarakat.

---

## Project Credits

- **Pemilik Layanan & Instansi**: **Pemerintah Desa Cibinuang**, Kecamatan Kuningan, Kabupaten Kuningan, Provinsi Jawa Barat.
- **Identitas Lambang Daerah**: Lambang Resmi Pemerintah Kabupaten Kuningan (*Rapih Winangun Kerta Raharja*).
- **Pengembangan & Pemeliharaan Repositori**: Tim Pengembang Sistem Informasi Desa Cibinuang ([`malikemperor09-dev`](https://github.com/malikemperor09-dev) / Kontributor Repositori [`desa-cibinuang`](https://github.com/malikemperor09-dev/desa-cibinuang)).
- **Sumber Data Cuaca & Pemetaan**: [Open-Meteo Weather API](https://open-meteo.com/) dan Kontributor [OpenStreetMap](https://www.openstreetmap.org/).
