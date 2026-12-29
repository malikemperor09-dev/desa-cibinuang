import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, dynamic>? details;

  const ApiException(this.statusCode, this.message, [this.details]);

  String? get code => details?['code']?.toString();

  @override
  String toString() => message;
}

class ApiService {
  static String? _authToken;
  static Map<String, dynamic>? _currentUser;
  static Map<String, dynamic>? _officeConfig;

  static String? get authToken => _authToken;
  static Map<String, dynamic>? get currentUser => _currentUser;
  static Map<String, dynamic>? get officeConfig => _officeConfig;
  static bool get isLoggedIn => _authToken != null && _authToken!.isNotEmpty;
  static bool get isAdmin => _currentUser?['role']?.toString() == 'admin';

  static void clearSession() {
    _authToken = null;
    _currentUser = null;
    _officeConfig = null;
  }

  /// Menghasilkan URL gambar lengkap. Untuk file privat (`pengaduan_`, `absensi_`),
  /// menyertakan token sesi hanya jika petugas/admin sedang login.
  static String resolveImageUrl(String? path, {bool includeAuthToken = false}) {
    if (path == null || path.isEmpty) return '';
    String fullUrl;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      fullUrl = path;
    } else {
      final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
      final rel = path.startsWith('/') ? path : '/$path';
      fullUrl = '$base$rel';
    }
    final isPrivateFile =
        path.contains('pengaduan_') || path.contains('absensi_');
    if ((includeAuthToken || isPrivateFile) &&
        _authToken != null &&
        _authToken!.isNotEmpty) {
      final sep = fullUrl.contains('?') ? '&' : '?';
      return '$fullUrl${sep}token=${Uri.encodeQueryComponent(_authToken!)}';
    }
    return fullUrl;
  }

  static String resolveDownloadUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final rel = path.startsWith('/') ? path : '/$path';
    return '$base$rel';
  }

  static Map<String, String> _headers({bool includeJson = true}) {
    final headers = <String, String>{};
    if (includeJson) {
      headers['Content-Type'] = 'application/json';
    }
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  static Uri _uri(String path, [Map<String, String>? query]) {
    final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$cleanPath');
    if (query != null && query.isNotEmpty) {
      return uri.replace(queryParameters: query);
    }
    return uri;
  }

  static dynamic _handleResponse(http.Response response) {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        response.statusCode,
        'Respons server tidak valid (${response.statusCode}).',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final msg = decoded['message']?.toString() ??
        'Permintaan gagal (${response.statusCode}).';
    final details = decoded['details'] is Map
        ? Map<String, dynamic>.from(decoded['details'] as Map)
        : null;
    throw ApiException(response.statusCode, msg, details);
  }

  static Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    try {
      final response = await http
          .get(_uri(path, query), headers: _headers(includeJson: false))
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        408,
        'Koneksi ke server backend timeout. Periksa jaringan atau pastikan server berjalan.',
        {'code': 'NETWORK_TIMEOUT'},
      );
    } catch (_) {
      throw ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
        const {'code': 'NETWORK_ERROR'},
      );
    }
  }

  static Future<dynamic> _post(String path, Map<String, dynamic> body) =>
      _sendWithBody('POST', path, body);

  static Future<dynamic> _put(String path, Map<String, dynamic> body) =>
      _sendWithBody('PUT', path, body);

  static Future<dynamic> _patch(String path, Map<String, dynamic> body) =>
      _sendWithBody('PATCH', path, body);

  static Future<dynamic> _sendWithBody(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final uri = _uri(path);
      final headers = _headers(includeJson: true);
      final encoded = jsonEncode(body);
      late http.Response response;
      if (method == 'PUT') {
        response = await http
            .put(uri, headers: headers, body: encoded)
            .timeout(ApiConfig.timeout);
      } else if (method == 'PATCH') {
        response = await http
            .patch(uri, headers: headers, body: encoded)
            .timeout(ApiConfig.timeout);
      } else {
        response = await http
            .post(uri, headers: headers, body: encoded)
            .timeout(ApiConfig.timeout);
      }
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        408,
        'Koneksi ke server backend timeout. Periksa jaringan Anda.',
        {'code': 'NETWORK_TIMEOUT'},
      );
    } catch (_) {
      throw ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
        const {'code': 'NETWORK_ERROR'},
      );
    }
  }

  static Future<dynamic> _delete(String path) async {
    try {
      final response = await http
          .delete(_uri(path), headers: _headers(includeJson: false))
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        408,
        'Koneksi ke server backend timeout.',
        {'code': 'NETWORK_TIMEOUT'},
      );
    } catch (_) {
      throw ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
        const {'code': 'NETWORK_ERROR'},
      );
    }
  }

  static Future<String> _xfileToBase64DataUri(XFile file) async {
    final bytes = await file.readAsBytes();
    final lowerName = file.name.toLowerCase();
    String mime = 'image/jpeg';
    if (lowerName.endsWith('.png')) {
      mime = 'image/png';
    } else if (lowerName.endsWith('.webp')) {
      mime = 'image/webp';
    } else if (lowerName.endsWith('.gif')) {
      mime = 'image/gif';
    }
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }

  // ==================== APP RELEASE / ANDROID APK INFO ====================

  static Future<Map<String, dynamic>> fetchAppReleaseInfo() async {
    final res = await _get('/api/app-release');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== PUBLIC INFO DESA ====================

  static Future<Map<String, dynamic>> fetchProfil() async {
    final res = await _get('/api/profil');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<List<Map<String, dynamic>>> fetchPemerintahan({
    bool includeInactive = false,
    String? query,
    String? level,
  }) async {
    final params = <String, String>{};
    if (includeInactive) params['all'] = '1';
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (level != null && level.trim().isNotEmpty) {
      params['level'] = level.trim();
    }
    final res = await _get('/api/pemerintahan', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchLembaga() async {
    final res = await _get('/api/lembaga');
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchBerita({
    int? limit,
    String? query,
    bool includeUnpublished = false,
  }) async {
    final params = <String, String>{};
    if (limit != null && limit > 0) params['limit'] = limit.toString();
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (includeUnpublished) params['all'] = '1';
    final res = await _get('/api/berita', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchAgenda() async {
    final res = await _get('/api/agenda');
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchJenisSurat() async {
    final res = await _get('/api/jenis-surat');
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchUmkm({
    bool includeInactive = false,
    String? query,
  }) async {
    final params = <String, String>{};
    if (includeInactive) params['all'] = '1';
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    final res = await _get('/api/umkm', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchGaleri({
    bool includeInactive = false,
    String? kategori,
    String? penempatan,
    String? query,
  }) async {
    final params = <String, String>{};
    if (includeInactive) params['all'] = '1';
    if (kategori != null && kategori.trim().isNotEmpty) {
      params['kategori'] = kategori.trim();
    }
    if (penempatan != null && penempatan.trim().isNotEmpty) {
      params['penempatan'] = penempatan.trim();
    }
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    final res = await _get('/api/galeri', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  // ==================== PRIVACY-BY-DESIGN: LACAK LAPORAN / SURAT ====================

  static Future<Map<String, dynamic>> trackLaporan({
    required String kodeReferensi,
    required String verifikasi,
  }) async {
    final res = await _post('/api/lacak', {
      'kode_referensi': kodeReferensi.trim().toUpperCase(),
      'verifikasi': verifikasi.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== LAYANAN MANDIRI / SURAT ====================

  static Future<List<Map<String, dynamic>>> fetchSurat({
    String? kode,
    String? status,
  }) async {
    final params = <String, String>{};
    if (kode != null && kode.trim().isNotEmpty) params['kode'] = kode.trim();
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    final res = await _get('/api/surat', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<Map<String, dynamic>> submitSurat({
    required String jenisSurat,
    required String namaLengkap,
    required String nik,
    required String noWa,
    required String keperluan,
  }) async {
    final res = await _post('/api/surat', {
      'jenis_surat': jenisSurat,
      'nama_lengkap': namaLengkap,
      'nik': nik,
      'no_wa': noWa,
      'keperluan': keperluan,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== PENGADUAN WARGA ====================

  static Future<List<Map<String, dynamic>>> fetchPengaduan({
    String? kode,
    String? status,
  }) async {
    final params = <String, String>{};
    if (kode != null && kode.trim().isNotEmpty) params['kode'] = kode.trim();
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    final res = await _get('/api/pengaduan', params);
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  static Future<Map<String, dynamic>> submitPengaduan({
    required String kategori,
    required String pesan,
    String? namaPelapor,
    String? noWa,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'kategori': kategori,
      'pesan': pesan,
    };
    if (namaPelapor != null && namaPelapor.trim().isNotEmpty) {
      payload['nama_pelapor'] = namaPelapor.trim();
    }
    if (noWa != null && noWa.trim().isNotEmpty) {
      payload['no_wa'] = noWa.trim();
    }
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }

    final res = await _post('/api/pengaduan', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== AUTH & ABSENSI ====================

  static Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    final res = await _post('/api/auth/login', {
      'username': username,
      'password': password,
    });
    final data = Map<String, dynamic>.from(res['data'] as Map);
    _authToken = data['token']?.toString();
    _currentUser = Map<String, dynamic>.from(data['user'] as Map);
    if (data['office'] is Map) {
      _officeConfig = Map<String, dynamic>.from(data['office'] as Map);
    }
    return data;
  }

  static Future<Map<String, dynamic>> scanQrAbsensi({
    required String qrToken,
    String? catatan,
  }) async {
    final res = await _post('/api/absensi/scan-qr', {
      'qr_token': qrToken.trim(),
      if (catatan != null && catatan.trim().isNotEmpty)
        'catatan': catatan.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> verifyLocation({
    required double latitude,
    required double longitude,
  }) async {
    final res = await _post('/api/absensi/verify-location', {
      'latitude': latitude,
      'longitude': longitude,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> submitAbsensi({
    required String jenis,
    required double latitude,
    required double longitude,
    required XFile foto,
    String? catatan,
  }) async {
    final fotoBase64 = await _xfileToBase64DataUri(foto);
    final res = await _post('/api/absensi', {
      'jenis': jenis,
      'latitude': latitude,
      'longitude': longitude,
      'foto_base64': fotoBase64,
      if (catatan != null && catatan.trim().isNotEmpty)
        'catatan': catatan.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<List<Map<String, dynamic>>> fetchAbsensiHistory() async {
    final res = await _get('/api/absensi');
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  // ==================== ADMIN: STRUKTUR PEMERINTAHAN CRUD ====================

  static Future<Map<String, dynamic>> createPemerintahan({
    required String nama,
    required String jabatan,
    required String level,
    int urutan = 0,
    String deskripsi = '',
    String kontak = '',
    bool aktif = true,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'nama': nama.trim(),
      'jabatan': jabatan.trim(),
      'level': level,
      'urutan': urutan,
      'deskripsi': deskripsi.trim(),
      'kontak': kontak.trim(),
      'aktif': aktif ? 1 : 0,
    };
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _post('/api/admin/pemerintahan', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updatePemerintahan({
    required int id,
    String? nama,
    String? jabatan,
    String? level,
    int? urutan,
    String? deskripsi,
    String? kontak,
    bool? aktif,
    XFile? foto,
    bool removeFoto = false,
  }) async {
    final payload = <String, dynamic>{};
    if (nama != null) payload['nama'] = nama.trim();
    if (jabatan != null) payload['jabatan'] = jabatan.trim();
    if (level != null) payload['level'] = level;
    if (urutan != null) payload['urutan'] = urutan;
    if (deskripsi != null) payload['deskripsi'] = deskripsi.trim();
    if (kontak != null) payload['kontak'] = kontak.trim();
    if (aktif != null) payload['aktif'] = aktif ? 1 : 0;
    if (removeFoto) payload['remove_foto'] = true;
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _put('/api/admin/pemerintahan/$id', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deletePemerintahan(int id) async {
    await _delete('/api/admin/pemerintahan/$id');
  }

  // ==================== ADMIN: QR ABSENSI & REKAP ====================

  static Future<Map<String, dynamic>> fetchActiveQrSession() async {
    final res = await _get('/api/admin/qr-absensi/active');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> createQrSession({
    required String jenis,
    required int durasiJam,
    String? judulSesi,
    String? jamBatasTepat,
  }) async {
    final res = await _post('/api/admin/qr-absensi/sessions', {
      'jenis': jenis,
      'durasi_jam': durasiJam,
      if (judulSesi != null && judulSesi.trim().isNotEmpty)
        'judul_sesi': judulSesi.trim(),
      if (jamBatasTepat != null && jamBatasTepat.trim().isNotEmpty)
        'jam_batas_tepat': jamBatasTepat.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> endQrSession(int sessionId) async {
    final res =
        await _post('/api/admin/qr-absensi/sessions/$sessionId/end', {});
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> fetchAbsensiRekap({
    String mode = 'harian',
    String? tanggal,
    String? bulan,
    String? query,
    String? jabatan,
    String? status,
  }) async {
    final params = <String, String>{'mode': mode};
    if (tanggal != null && tanggal.isNotEmpty) params['tanggal'] = tanggal;
    if (bulan != null && bulan.isNotEmpty) params['bulan'] = bulan;
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (jabatan != null && jabatan.trim().isNotEmpty) {
      params['jabatan'] = jabatan.trim();
    }
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    final res = await _get('/api/admin/absensi/rekap', params);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<String> exportAbsensiRekapCsv({
    String mode = 'harian',
    String? tanggal,
    String? bulan,
    String? query,
    String? jabatan,
    String? status,
  }) async {
    final params = <String, String>{
      'mode': mode,
      'format': 'csv',
    };
    if (tanggal != null && tanggal.isNotEmpty) params['tanggal'] = tanggal;
    if (bulan != null && bulan.isNotEmpty) params['bulan'] = bulan;
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (jabatan != null && jabatan.trim().isNotEmpty) {
      params['jabatan'] = jabatan.trim();
    }
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    final response = await http
        .get(_uri('/api/admin/absensi/rekap', params),
            headers: _headers(includeJson: false))
        .timeout(ApiConfig.timeout);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.body;
    }
    throw ApiException(
        response.statusCode, 'Gagal mengekspor laporan rekap absensi.');
  }

  static Future<Map<String, dynamic>> updateDailyAttendanceStatus({
    required int userId,
    required String tanggal,
    required String status,
    String keterangan = '',
  }) async {
    final res = await _put('/api/admin/absensi/status-harian', {
      'user_id': userId,
      'tanggal': tanggal,
      'status': status,
      'keterangan': keterangan.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== ADMIN / PERANGKAT GENERAL MANAGEMENT ====================

  static Future<Map<String, dynamic>> fetchDashboard() async {
    final res = await _get('/api/admin/dashboard');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateSuratStatus({
    required int id,
    required String status,
    String? catatanAdmin,
  }) async {
    final res = await _patch('/api/admin/surat/$id/status', {
      'status': status,
      if (catatanAdmin != null) 'catatan_admin': catatanAdmin.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteSurat(int id) async {
    await _delete('/api/admin/surat/$id');
  }

  static Future<Map<String, dynamic>> updatePengaduanStatus({
    required int id,
    required String status,
    String? tanggapanAdmin,
  }) async {
    final res = await _patch('/api/admin/pengaduan/$id/status', {
      'status': status,
      if (tanggapanAdmin != null) 'tanggapan_admin': tanggapanAdmin.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deletePengaduan(int id) async {
    await _delete('/api/admin/pengaduan/$id');
  }

  static Future<Map<String, dynamic>> createBerita({
    required String judul,
    required String isiLengkap,
    String? tanggal,
    String? snippet,
    String? gambarUrl,
    XFile? foto,
    bool isPublished = true,
  }) async {
    final payload = <String, dynamic>{
      'judul': judul.trim(),
      'isi_lengkap': isiLengkap.trim(),
      if (tanggal != null && tanggal.trim().isNotEmpty)
        'tanggal': tanggal.trim(),
      if (snippet != null && snippet.trim().isNotEmpty)
        'snippet': snippet.trim(),
      if (gambarUrl != null && gambarUrl.trim().isNotEmpty)
        'gambar_url': gambarUrl.trim(),
      'is_published': isPublished,
    };
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _post('/api/admin/berita', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateBerita({
    required int id,
    required String judul,
    required String isiLengkap,
    String? tanggal,
    String? snippet,
    String? gambarUrl,
    XFile? foto,
    bool removeFoto = false,
    required bool isPublished,
  }) async {
    final payload = <String, dynamic>{
      'judul': judul.trim(),
      'isi_lengkap': isiLengkap.trim(),
      if (tanggal != null && tanggal.trim().isNotEmpty)
        'tanggal': tanggal.trim(),
      if (snippet != null && snippet.trim().isNotEmpty)
        'snippet': snippet.trim(),
      'is_published': isPublished,
    };
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    } else if (removeFoto) {
      payload['remove_foto'] = true;
    } else if (gambarUrl != null) {
      payload['gambar_url'] = gambarUrl.trim();
    }
    final res = await _put('/api/admin/berita/$id', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteBerita(int id) async {
    await _delete('/api/admin/berita/$id');
  }

  static Future<Map<String, dynamic>> createAgenda({
    required String judul,
    required String waktuLabel,
    String? lokasi,
    String? deskripsi,
  }) async {
    final res = await _post('/api/admin/agenda', {
      'judul': judul.trim(),
      'waktu_label': waktuLabel.trim(),
      if (lokasi != null && lokasi.trim().isNotEmpty) 'lokasi': lokasi.trim(),
      if (deskripsi != null && deskripsi.trim().isNotEmpty)
        'deskripsi': deskripsi.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateAgenda({
    required int id,
    required String judul,
    required String waktuLabel,
    String? lokasi,
    String? deskripsi,
  }) async {
    final res = await _put('/api/admin/agenda/$id', {
      'judul': judul.trim(),
      'waktu_label': waktuLabel.trim(),
      'lokasi': lokasi?.trim() ?? '',
      'deskripsi': deskripsi?.trim() ?? '',
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteAgenda(int id) async {
    await _delete('/api/admin/agenda/$id');
  }

  // ==================== ADMIN: PROFIL, LEMBAGA, UMKM & BACKUP ====================

  static Future<Map<String, dynamic>> updateProfilDesa({
    required String sejarah,
    required String visi,
    required String misi,
    required String email,
    required String telepon,
    required String alamat,
    List<Map<String, dynamic>>? statistik,
  }) async {
    final payload = <String, dynamic>{
      'sejarah': sejarah.trim(),
      'visi': visi.trim(),
      'misi': misi.trim(),
      'email': email.trim(),
      'telepon': telepon.trim(),
      'alamat': alamat.trim(),
    };
    if (statistik != null) payload['statistik'] = statistik;
    final res = await _put('/api/admin/profil', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> createLembaga({
    required String nama,
    required String pimpinan,
    required String deskripsi,
    int urutan = 0,
    List<Map<String, String>>? pengurus,
  }) async {
    final res = await _post('/api/admin/lembaga', {
      'nama': nama.trim(),
      'pimpinan': pimpinan.trim(),
      'deskripsi': deskripsi.trim(),
      'urutan': urutan,
      if (pengurus != null) 'pengurus': pengurus,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateLembaga({
    required int id,
    required String nama,
    required String pimpinan,
    required String deskripsi,
    int urutan = 0,
    List<Map<String, String>>? pengurus,
  }) async {
    final res = await _put('/api/admin/lembaga/$id', {
      'nama': nama.trim(),
      'pimpinan': pimpinan.trim(),
      'deskripsi': deskripsi.trim(),
      'urutan': urutan,
      if (pengurus != null) 'pengurus': pengurus,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteLembaga(int id) async {
    await _delete('/api/admin/lembaga/$id');
  }

  static Future<Map<String, dynamic>> createUmkm({
    required String nama,
    required String kategori,
    required String pelakuUsaha,
    required String lokasi,
    required String deskripsi,
    String infoUnggulan = '',
    String kontakWa = '',
    String? fotoUrl,
    int urutan = 0,
    bool aktif = true,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'nama': nama.trim(),
      'kategori': kategori.trim(),
      'pelaku_usaha': pelakuUsaha.trim(),
      'lokasi': lokasi.trim(),
      'deskripsi': deskripsi.trim(),
      'info_unggulan': infoUnggulan.trim(),
      'kontak_wa': kontakWa.trim(),
      'urutan': urutan,
      'aktif': aktif ? 1 : 0,
    };
    if (fotoUrl != null && fotoUrl.trim().isNotEmpty) {
      payload['foto_url'] = fotoUrl.trim();
    }
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _post('/api/admin/umkm', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateUmkm({
    required int id,
    required String nama,
    required String kategori,
    required String pelakuUsaha,
    required String lokasi,
    required String deskripsi,
    String infoUnggulan = '',
    String kontakWa = '',
    String? fotoUrl,
    int urutan = 0,
    bool aktif = true,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'nama': nama.trim(),
      'kategori': kategori.trim(),
      'pelaku_usaha': pelakuUsaha.trim(),
      'lokasi': lokasi.trim(),
      'deskripsi': deskripsi.trim(),
      'info_unggulan': infoUnggulan.trim(),
      'kontak_wa': kontakWa.trim(),
      'urutan': urutan,
      'aktif': aktif ? 1 : 0,
    };
    if (fotoUrl != null) payload['foto_url'] = fotoUrl.trim();
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _put('/api/admin/umkm/$id', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteUmkm(int id) async {
    await _delete('/api/admin/umkm/$id');
  }

  static Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _post('/api/auth/change-password', {
      'old_password': oldPassword,
      'new_password': newPassword,
    });
  }

  static Future<Map<String, dynamic>> fetchBackups() async {
    final res = await _get('/api/admin/backups');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> createBackupSnapshot() async {
    final res = await _post('/api/admin/backups', {});
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  // ==================== ADMIN: GALERI FOTO / MANAJEMEN FOTO DESA ====================

  static Future<Map<String, dynamic>> createGaleriFoto({
    required String judul,
    required String kategori,
    String deskripsi = '',
    String penempatan = 'galeri',
    int urutan = 0,
    bool isFeatured = false,
    bool aktif = true,
    String? fotoUrl,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'judul': judul.trim(),
      'deskripsi': deskripsi.trim(),
      'kategori': kategori.trim(),
      'penempatan': penempatan.trim(),
      'urutan': urutan,
      'is_featured': isFeatured ? 1 : 0,
      'aktif': aktif ? 1 : 0,
    };
    if (fotoUrl != null && fotoUrl.trim().isNotEmpty) {
      payload['foto_url'] = fotoUrl.trim();
    }
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _post('/api/admin/galeri', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateGaleriFoto({
    required int id,
    required String judul,
    required String kategori,
    String deskripsi = '',
    String penempatan = 'galeri',
    int urutan = 0,
    bool isFeatured = false,
    bool aktif = true,
    String? fotoUrl,
    XFile? foto,
  }) async {
    final payload = <String, dynamic>{
      'judul': judul.trim(),
      'deskripsi': deskripsi.trim(),
      'kategori': kategori.trim(),
      'penempatan': penempatan.trim(),
      'urutan': urutan,
      'is_featured': isFeatured ? 1 : 0,
      'aktif': aktif ? 1 : 0,
    };
    if (fotoUrl != null && fotoUrl.trim().isNotEmpty) {
      payload['foto_url'] = fotoUrl.trim();
    }
    if (foto != null) {
      payload['foto_base64'] = await _xfileToBase64DataUri(foto);
    }
    final res = await _put('/api/admin/galeri/$id', payload);
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<void> deleteGaleriFoto(int id) async {
    await _delete('/api/admin/galeri/$id');
  }

  // ==================== ADMIN & PERANGKAT: QR PERMANEN + SESI KERJA 12 JAM ====================

  static Future<Map<String, dynamic>> fetchMyWorkSession() async {
    final res = await _get('/api/absensi/my-session');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> fetchAdminQrPerangkat() async {
    final res = await _get('/api/admin/qr-perangkat');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> generatePermanentQrPerangkat({
    int? userId,
    List<int>? userIds,
    bool all = false,
    bool regenerate = false,
  }) async {
    final payload = <String, dynamic>{
      'regenerate': regenerate,
      if (all) 'all': true,
      if (userId != null) 'user_id': userId,
      if (userIds != null && userIds.isNotEmpty) 'user_ids': userIds,
    };
    final res = await _post('/api/admin/qr-perangkat/generate', payload);
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> togglePermanentQrStatus({
    required int qrId,
    required bool isActive,
  }) async {
    final res = await _patch('/api/admin/qr-perangkat/$qrId/toggle', {
      'is_active': isActive,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateWorkSessionSettings({
    required int durasiSesiJam,
    required String jamMasukBaku,
    required int toleransiMenit,
  }) async {
    final res = await _put('/api/admin/qr-perangkat/settings', {
      'durasi_sesi_jam': durasiSesiJam,
      'jam_masuk_baku': jamMasukBaku.trim(),
      'toleransi_menit': toleransiMenit,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }
}
