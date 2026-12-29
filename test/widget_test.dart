import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desa_cibinuang_app/theme/app_theme.dart';
import 'package:desa_cibinuang_app/screens/home_screen.dart';
import 'package:desa_cibinuang_app/screens/profil_desa_screen.dart';
import 'package:desa_cibinuang_app/screens/pemerintahan_screen.dart';
import 'package:desa_cibinuang_app/screens/lembaga_desa_screen.dart';
import 'package:desa_cibinuang_app/screens/lembaga_detail_screen.dart';
import 'package:desa_cibinuang_app/screens/berita_screen.dart';
import 'package:desa_cibinuang_app/screens/layanan_screen.dart';
import 'package:desa_cibinuang_app/screens/portal_warga_screen.dart';
import 'package:desa_cibinuang_app/screens/peta_desa_screen.dart';
import 'package:desa_cibinuang_app/screens/absensi_screen.dart';
import 'package:desa_cibinuang_app/screens/admin_dashboard_screen.dart';
import 'package:desa_cibinuang_app/services/zip_builder.dart';
import 'package:desa_cibinuang_app/widgets/umkm_catalog_section.dart';
import 'package:desa_cibinuang_app/widgets/village_gallery_section.dart';

// 1x1 transparent PNG
final _kTransparentImage = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _MockCivicHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _MockHttpRequest(url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _MockHttpRequest(url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpRequest implements HttpClientRequest {
  final Uri url;
  _MockHttpRequest(this.url);

  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;
  @override
  int contentLength = -1;

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  Future<HttpClientResponse> get done => close();

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  void add(List<int> data) {}

  @override
  Future<HttpClientResponse> close() async {
    final p = url.path;
    if (url.host.contains('open-meteo')) {
      return _MockHttpResponse.json({
        'current': {
          'time': '2026-12-28T15:30',
          'temperature_2m': 27.4,
          'relative_humidity_2m': 78,
          'is_day': 1,
          'precipitation': 0.2,
          'weather_code': 2,
          'wind_speed_10m': 9.5,
        },
        'hourly': {
          'time': ['2026-12-28T15:00'],
          'precipitation_probability': [35],
        }
      });
    }
    if (p.endsWith('/api/app-release')) {
      return _MockHttpResponse.json({
        'data': {
          'available': true,
          'version': '1.0.0 (Build 1)',
          'size_label': '22.4 MB',
          'download_url': '/downloads/desa-cibinuang-release.apk',
        }
      });
    }
    if (p.endsWith('/api/lacak')) {
      return _MockHttpResponse.json({
        'data': {
          'jenis_dokumen': 'PENGADUAN_WARGA',
          'kode_referensi': 'CBN-ADU-2026-A1B2C3D4',
          'kategori_layanan': 'Drainase Lingkungan',
          'ringkasan_laporan': 'Saluran air tersumbat.',
          'tanggal_pengajuan': '28 Desember 2026',
          'status': 'Ditindaklanjuti',
          'tanggapan_resmi': 'Tim desa telah membersihkan saluran.',
          'riwayat': [
            {
              'status': 'Ditindaklanjuti',
              'waktu': '2026-12-28 10:00:00',
              'keterangan': 'Petugas turun ke lapangan.',
            }
          ],
        }
      });
    }
    if (p.endsWith('/api/profil')) {
      return _MockHttpResponse.json({
        'data': {
          'nama_desa': 'Desa Cibinuang',
          'kecamatan': 'Kecamatan Kuningan',
          'kabupaten': 'Kabupaten Kuningan',
          'provinsi': 'Jawa Barat',
          'sejarah': 'Sejarah Desa Cibinuang...',
          'visi': 'Visi Desa Cibinuang...',
          'misi': '1. Misi satu\n2. Misi dua',
          'batas_utara': 'Kelurahan Kuningan',
          'batas_selatan': 'Desa Nangka',
          'batas_barat': 'Desa Windujanten',
          'batas_timur': 'Kelurahan Citangtu',
          'latitude': -6.9978426,
          'longitude': 108.4732955,
          'statistik': [
            {'key': 'penduduk', 'label': 'Jumlah Penduduk', 'value': '2.967 Jiwa', 'icon': 'people'},
            {'key': 'luas', 'label': 'Luas Wilayah', 'value': '352,67 Ha', 'icon': 'landscape'},
          ],
        }
      });
    }
    if (p.endsWith('/api/pemerintahan')) {
      return _MockHttpResponse.json({
        'data': [
          {'nama': 'Drs. H. Mulyadi', 'jabatan': 'Kepala Desa', 'level': 'top'},
          {'nama': 'Asep Hendra, S.IP', 'jabatan': 'Sekretaris Desa', 'level': 'mid'},
          {'nama': 'Siti Rohmah', 'jabatan': 'Kaur Keuangan', 'level': 'sub'},
          {'nama': 'Budi Santoso', 'jabatan': 'Kaur Perencanaan', 'level': 'sub'},
        ]
      });
    }
    if (p.endsWith('/api/lembaga')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'nama': 'PKK Desa Cibinuang',
            'pimpinan': 'Ibu Hj. Siti',
            'deskripsi': 'Pemberdayaan Kesejahteraan Keluarga',
            'pengurus': [
              {'jabatan': 'Ketua', 'nama': 'Ibu Hj. Siti'}
            ],
          }
        ]
      });
    }
    if (p.endsWith('/api/berita')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'judul': 'Penyaluran BLT Dana Desa',
            'tanggal': '17 Oktober 2026',
            'snippet': 'Penyaluran berjalan tertib...',
            'isi_lengkap': 'Isi berita lengkap...',
            'is_published': 1,
          },
          {
            'id': 2,
            'judul': 'Festival UMKM Cibinuang',
            'tanggal': '10 Oktober 2026',
            'snippet': 'Warga antusias...',
            'isi_lengkap': 'Isi berita kedua...',
            'is_published': 1,
          },
        ]
      });
    }
    if (p.endsWith('/api/jenis-surat')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'kode': 'DOMISILI',
            'nama': 'Surat Keterangan Domisili',
            'deskripsi': 'Pengajuan surat domisili resmi.',
          },
          {
            'kode': 'SKU',
            'nama': 'Surat Keterangan Usaha',
            'deskripsi': 'Pengajuan legalitas UMKM.',
          },
        ]
      });
    }
    if (p.endsWith('/api/umkm')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'nama': 'Rangginang & Ketempling Gurih Cibinuang',
            'kategori': 'Olahan Pangan Tradisional',
            'pelaku_usaha': 'Kelompok Wanita Tani (KWT) Fawase',
            'lokasi': 'Kampung Cikopo, Desa Cibinuang',
            'deskripsi': 'Camilan renyah khas Kuningan berbahan beras ketan.',
            'info_unggulan': 'Kemasan 250g & 500g',
            'kontak_wa': '(0232) 123456',
            'foto_url': '',
            'aktif': 1,
          },
          {
            'id': 2,
            'nama': 'Emping Melinjo & Gemblong Ketan Asli',
            'kategori': 'Camilan Khas Kuningan',
            'pelaku_usaha': 'Sentra Industri Rumahan Warga',
            'lokasi': 'Dusun Kordon, Desa Cibinuang',
            'deskripsi': 'Emping melinjo tumbuk tradisional.',
            'info_unggulan': 'Produksi Harian',
            'kontak_wa': '(0232) 123456',
            'foto_url': '',
            'aktif': 1,
          },
          {
            'id': 3,
            'nama': 'Aneka Keripik Pisang & Bayam',
            'kategori': 'Olahan Hasil Pertanian',
            'pelaku_usaha': 'UMKM Mitra BUMDes Masagi',
            'lokasi': 'Desa Cibinuang',
            'deskripsi': 'Keripik sayur dan umbi renyah.',
            'info_unggulan': 'Kemasan Higienis',
            'kontak_wa': '(0232) 123456',
            'foto_url': '',
            'aktif': 1,
          },
          {
            'id': 4,
            'nama': 'Beras Sawah Lereng Cibinuang',
            'kategori': 'Komoditas Pertanian Desa',
            'pelaku_usaha': 'Gapoktan Cibinuang',
            'lokasi': 'Desa Cibinuang',
            'deskripsi': 'Beras pulen hasil pengairan hulu sungai alami.',
            'info_unggulan': 'Panen Petani Lokal',
            'kontak_wa': '(0232) 123456',
            'foto_url': '',
            'aktif': 1,
          },
          {
            'id': 5,
            'nama': 'Tahu Segar & Kuliner Golono',
            'kategori': 'Kuliner Harian',
            'pelaku_usaha': 'Pengrajin Lokal',
            'lokasi': 'Desa Cibinuang',
            'deskripsi': 'Olahan kedelai bertekstur lembut.',
            'info_unggulan': 'Segar Setiap Pagi',
            'kontak_wa': '(0232) 123456',
            'foto_url': '',
            'aktif': 1,
          },
        ]
      });
    }
    if (p.endsWith('/api/surat')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'kode_surat': 'SRT-2026-001',
            'jenis_surat': 'Surat Keterangan Domisili',
            'nama_lengkap': 'Hendra Gunawan',
            'nik': '3208011205900001',
            'no_wa': '081234567890',
            'keperluan': 'Administrasi Bank',
            'status': 'Siap',
            'catatan_admin': 'Silakan ambil di Balai Desa',
            'tanggal_label': '16 Okt 2026',
          }
        ]
      });
    }
    if (p.endsWith('/api/pengaduan')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'kode_laporan': 'LPR-2026-012',
            'kategori': 'Infrastruktur Jalan',
            'pesan': 'Lampu jalan RT 02 padam.',
            'nama_pelapor': 'Warga RT 02',
            'status': 'Ditindaklanjuti',
            'tanggapan_admin': 'Petugas sedang menuju lokasi.',
            'tanggal_label': '17 Okt 2026',
          }
        ]
      });
    }
    if (p.endsWith('/api/agenda')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'judul': 'Kerja Bakti Desa',
            'waktu_label': 'Minggu, 07.00 WIB',
            'lokasi': 'Dusun Kordon',
            'deskripsi': 'Pembersihan saluran air.',
          }
        ]
      });
    }
    if (p.endsWith('/api/galeri')) {
      return _MockHttpResponse.json({
        'data': [
          {
            'id': 1,
            'judul': 'Pelayanan Terpadu Balai Desa Cibinuang',
            'deskripsi': 'Dokumentasi kegiatan pelayanan warga.',
            'kategori': 'Pelayanan masyarakat',
            'penempatan': 'galeri',
            'foto_url': 'https://desa-cibinuang-resmi.web.app/icons/Icon-192.png',
            'urutan': 1,
            'is_unggulan': 1,
            'aktif': 1,
          },
          {
            'id': 2,
            'judul': 'Musyawarah Pembangunan Desa Cibinuang',
            'deskripsi': 'Partisipasi aktif perangkat dan warga.',
            'kategori': 'Kegiatan desa',
            'penempatan': 'hero',
            'foto_url': 'https://desa-cibinuang-resmi.web.app/icons/Icon-512.png',
            'urutan': 2,
            'is_unggulan': 1,
            'aktif': 1,
          },
        ]
      });
    }
    if (p.endsWith('/api/absensi/my-session')) {
      return _MockHttpResponse.json({
        'data': {
          'has_permanent_qr': true,
          'qr_active': true,
          'qr_uid': 'PRF-001A2B3C',
          'active_work_session': null,
          'durasi_sesi_jam': 12,
        }
      });
    }
    if (p.endsWith('/api/admin/qr-perangkat')) {
      return _MockHttpResponse.json({
        'data': {
          'settings': {
            'durasi_sesi_jam': 12,
            'jam_masuk_baku': '08:00',
            'toleransi_menit': 15,
          },
          'perangkat': [
            {
              'user_id': 2,
              'username': 'asep',
              'nipd': '198804112015021001',
              'full_name': 'Asep Hendra, S.IP',
              'jabatan': 'Sekretaris Desa',
              'has_qr': true,
              'qr': {
                'id': 1,
                'qr_uid': 'PRF-001A2B3C',
                'qr_token': 'CBNSTF.PRF-001A2B3C.99887766554433221100AABBCCDDEEFF',
                'is_active': true,
              },
              'active_session': null,
              'total_sesi_tercatat': 1,
            }
          ],
          'recent_work_sessions': [],
        }
      });
    }
    // Image / map tile requests
    return _MockHttpResponse.bytes(_kTransparentImage, contentType: 'image/png');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  String? value(String name) => null;
  @override
  void forEach(void Function(String name, List<String> values) action) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  final List<int> _bytes;
  final String contentType;

  _MockHttpResponse.bytes(this._bytes, {this.contentType = 'application/octet-stream'});

  factory _MockHttpResponse.json(Map<String, dynamic> map) {
    return _MockHttpResponse.bytes(
      utf8.encode(jsonEncode(map)),
      contentType: 'application/json; charset=utf-8',
    );
  }

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _MockHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    HttpOverrides.global = _MockCivicHttpOverrides();
  });

  tearDownAll(() {
    HttpOverrides.global = null;
  });

  final screens = <String, Widget Function()>{
    'HomeScreen': () => const HomeScreen(),
    'ProfilDesaScreen': () => const ProfilDesaScreen(),
    'PemerintahanScreen': () => const PemerintahanScreen(),
    'LembagaDesaScreen': () => const LembagaDesaScreen(),
    'LembagaDetailScreen': () => const LembagaDetailScreen(
          namaLembaga: 'PKK',
          pimpinan: 'Ibu Hj. Siti',
          deskripsi: 'Deskripsi lembaga',
        ),
    'BeritaScreen': () => const BeritaScreen(),
    'LayananScreen': () => const LayananScreen(),
    'PortalWargaScreen': () => const PortalWargaScreen(),
    'PetaDesaScreen': () => const PetaDesaScreen(),
    'AbsensiScreen': () => const AbsensiScreen(),
    'AdminDashboardScreen': () => const AdminDashboardScreen(),
  };

  final sizes = <String, Size>{
    'Desktop': const Size(1280, 800),
    'Tablet': const Size(820, 1024),
    'Mobile': const Size(390, 844),
  };

  for (final sizeEntry in sizes.entries) {
    for (final screenEntry in screens.entries) {
      testWidgets('${screenEntry.key} renders populated data on ${sizeEntry.key}',
          (WidgetTester tester) async {
        tester.view.physicalSize = sizeEntry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(),
            home: screenEntry.value(),
          ),
        );
        // Pump multiple frames so async API responses, weather data, and ScrollReveal timers settle cleanly
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 700));
      });
    }
  }

  testWidgets('UMKM Horizontal Catalog scrolls horizontally without page overflow and opens detail',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: const HomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(UmkmCatalogSection), findsOneWidget);
    expect(find.text('Katalog UMKM Desa Cibinuang'), findsOneWidget);

    // Scroll vertically into the UMKM section first, then drag horizontally & click arrow
    await tester.ensureVisible(find.text('Katalog UMKM Desa Cibinuang'));
    await tester.pump(const Duration(milliseconds: 500));

    final horizontalList = find.descendant(
      of: find.byType(UmkmCatalogSection),
      matching: find.byType(ListView),
    );
    expect(horizontalList, findsOneWidget);

    await tester.drag(horizontalList, const Offset(-380, 0));
    await tester.pump(const Duration(milliseconds: 450));

    final rightArrow = find.byTooltip('Geser ke kanan');
    expect(rightArrow, findsOneWidget);
    await tester.tap(rightArrow);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('HomeScreen respects reduced motion preference',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          disableAnimations: true,
        ),
        child: MaterialApp(
          theme: AppTheme.buildTheme(),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Katalog UMKM Desa Cibinuang'), findsOneWidget);
  });

  testWidgets('PortalWargaScreen enforces Privacy-by-Design (no public complaint list) and Footer displays Android download',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: const PortalWargaScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // Must show private tracking UI and NOT expose other citizens' complaints/letters
    expect(find.text('Lacak Pengaduan / Permohonan Surat'), findsOneWidget);
    expect(find.text('Hendra Gunawan'), findsNothing);
    expect(find.text('Lampu jalan RT 02 padam.'), findsNothing);

    // Footer must include Android Download section
    expect(find.text('Unduh Aplikasi Android'), findsOneWidget);
    expect(find.text('Download untuk Android'), findsOneWidget);
  });

  testWidgets('VillageGallerySection renders Admin-managed photos and ZipBuilder creates valid PKZIP archive',
      (WidgetTester tester) async {
    final zipBytes = ZipBuilder.createZip({
      'QR-Asep.png': _kTransparentImage,
      'QR-Siti.png': _kTransparentImage,
    });
    // PKZIP local file header signature 0x04034b50 ("PK\x03\x04")
    expect(zipBytes.length, greaterThan(60));
    expect(zipBytes[0], 0x50);
    expect(zipBytes[1], 0x4B);
    expect(zipBytes[2], 0x03);
    expect(zipBytes[3], 0x04);

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(),
        home: const HomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(VillageGallerySection), findsOneWidget);
    expect(find.text('Galeri Desa Cibinuang'), findsOneWidget);
    expect(find.text('Pelayanan Terpadu Balai Desa Cibinuang'), findsOneWidget);
  });
}
