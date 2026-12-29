import 'dart:io';
import 'dart:typed_data';

Future<String?> saveBinaryFilePlatform({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  final dir = Directory.systemTemp;
  final out = File('${dir.path}${Platform.pathSeparator}$filename');
  await out.writeAsBytes(bytes, flush: true);
  return out.path;
}

Future<bool> printQrCardsHtmlPlatform(String htmlDocument) async {
  return false;
}
