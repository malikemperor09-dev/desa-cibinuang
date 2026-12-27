import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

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

  static String resolveImageUrl(String? path) {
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
    throw ApiException(response.statusCode, msg);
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
        'Koneksi ke server backend timeout. Pastikan backend sudah berjalan.',
      );
    } catch (_) {
      throw const ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
      );
    }
  }

  static Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final response = await http
          .post(
            _uri(path),
            headers: _headers(includeJson: true),
            body: jsonEncode(body),
          )
          .timeout(ApiConfig.timeout);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        408,
        'Koneksi ke server backend timeout. Pastikan backend sudah berjalan.',
      );
    } catch (_) {
      throw const ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
      );
    }
  }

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
        response = await http.put(uri, headers: headers, body: encoded).timeout(ApiConfig.timeout);
      } else if (method == 'PATCH') {
        response = await http.patch(uri, headers: headers, body: encoded).timeout(ApiConfig.timeout);
      } else {
        response = await http.post(uri, headers: headers, body: encoded).timeout(ApiConfig.timeout);
      }
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        408,
        'Koneksi ke server backend timeout. Pastikan backend sudah berjalan.',
      );
    } catch (_) {
      throw const ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
      );
    }
  }

  static Future<dynamic> _put(String path, Map<String, dynamic> body) =>
      _sendWithBody('PUT', path, body);

  static Future<dynamic> _patch(String path, Map<String, dynamic> body) =>
      _sendWithBody('PATCH', path, body);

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
        'Koneksi ke server backend timeout. Pastikan backend sudah berjalan.',
      );
    } catch (_) {
      throw const ApiException(
        0,
        'Tidak dapat terhubung ke server backend (${ApiConfig.baseUrl}).',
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

  // ==================== PUBLIC INFO DESA ====================

  static Future<Map<String, dynamic>> fetchProfil() async {
    final res = await _get('/api/profil');
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<List<Map<String, dynamic>>> fetchPemerintahan() async {
    final res = await _get('/api/pemerintahan');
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

  // ==================== LAYANAN MANDIRI / SURAT ====================

  static Future<List<Map<String, dynamic>>> fetchSurat({
    String? kode,
    String? status,
  }) async {
    final params = <String, String>{};
    if (kode != null && kode.trim().isNotEmpty) params['kode'] = kode.trim();
    if (status != null && status.trim().isNotEmpty) params['status'] = status.trim();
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
    if (status != null && status.trim().isNotEmpty) params['status'] = status.trim();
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
      if (catatan != null && catatan.trim().isNotEmpty) 'catatan': catatan.trim(),
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<List<Map<String, dynamic>>> fetchAbsensiHistory() async {
    final res = await _get('/api/absensi');
    return List<Map<String, dynamic>>.from(
      (res['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
    );
  }

  // ==================== ADMIN / PERANGKAT MANAGEMENT ====================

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
    bool isPublished = true,
  }) async {
    final res = await _post('/api/admin/berita', {
      'judul': judul.trim(),
      'isi_lengkap': isiLengkap.trim(),
      if (tanggal != null && tanggal.trim().isNotEmpty) 'tanggal': tanggal.trim(),
      if (snippet != null && snippet.trim().isNotEmpty) 'snippet': snippet.trim(),
      'is_published': isPublished,
    });
    return Map<String, dynamic>.from(res['data'] as Map);
  }

  static Future<Map<String, dynamic>> updateBerita({
    required int id,
    required String judul,
    required String isiLengkap,
    String? tanggal,
    String? snippet,
    required bool isPublished,
  }) async {
    final res = await _put('/api/admin/berita/$id', {
      'judul': judul.trim(),
      'isi_lengkap': isiLengkap.trim(),
      if (tanggal != null && tanggal.trim().isNotEmpty) 'tanggal': tanggal.trim(),
      if (snippet != null && snippet.trim().isNotEmpty) 'snippet': snippet.trim(),
      'is_published': isPublished,
    });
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
      if (deskripsi != null && deskripsi.trim().isNotEmpty) 'deskripsi': deskripsi.trim(),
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
}
