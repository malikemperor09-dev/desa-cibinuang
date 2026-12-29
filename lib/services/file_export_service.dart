import 'dart:typed_data';
import 'file_export_io.dart'
    if (dart.library.html) 'file_export_web.dart' as impl;

class FileExportService {
  /// Mengunduh file biner (`.png`, `.zip`, `.csv`) langsung di dalam browser / perangkat
  /// tanpa dialihkan ke tab eksternal yang membingungkan pengguna.
  static Future<String?> downloadBytes({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) =>
      impl.saveBinaryFilePlatform(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );

  /// Membuka lembar cetak kartu QR resmi Perangkat Desa Cibinuang (auto print dialog).
  static Future<bool> printHtmlDocument(String htmlDocument) =>
      impl.printQrCardsHtmlPlatform(htmlDocument);
}
