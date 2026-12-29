import 'dart:convert';
import 'dart:typed_data';

/// Encoder ZIP murni Dart (STORE / uncompressed method, CRC-32 standar PKZIP)
/// tanpa perlu package tambahan! Karena file PNG QR sudah terkompresi DEFLATE,
/// metode STORE menghasilkan arsip `.zip` standar yang 100% kompatibel dengan Windows, Android, macOS, & Linux.
class ZipBuilder {
  static final List<int> _crcTable = _buildCrc32Table();

  static List<int> _buildCrc32Table() {
    final table = List<int>.filled(256, 0);
    for (int n = 0; n < 256; n++) {
      int c = n;
      for (int k = 0; k < 8; k++) {
        if ((c & 1) != 0) {
          c = 0xedb88320 ^ (c >>> 1);
        } else {
          c = c >>> 1;
        }
      }
      table[n] = c;
    }
    return table;
  }

  static int _crc32(Uint8List bytes) {
    int c = 0xffffffff;
    for (int i = 0; i < bytes.length; i++) {
      c = _crcTable[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
    }
    return (c ^ 0xffffffff) & 0xffffffff;
  }

  static Uint8List createZip(Map<String, Uint8List> files) {
    final out = BytesBuilder(copy: false);
    final centralDir = BytesBuilder(copy: false);
    int offset = 0;
    int count = 0;

    final now = DateTime.now();
    final dosTime = ((now.hour & 0x1f) << 11) |
        ((now.minute & 0x3f) << 5) |
        ((now.second ~/ 2) & 0x1f);
    final dosDate = (((now.year - 1980).clamp(0, 127)) << 9) |
        ((now.month & 0x0f) << 5) |
        (now.day & 0x1f);

    for (final entry in files.entries) {
      final nameBytes = Uint8List.fromList(utf8.encode(entry.key));
      final data = entry.value;
      final crc = _crc32(data);
      final size = data.length;

      // Local File Header (30 bytes + filename)
      final lfh = ByteData(30);
      lfh.setUint32(0, 0x04034b50, Endian.little);
      lfh.setUint16(4, 20, Endian.little); // version needed
      lfh.setUint16(6, 0x0800, Endian.little); // UTF-8 filename flag
      lfh.setUint16(8, 0, Endian.little); // method 0 = STORE
      lfh.setUint16(10, dosTime, Endian.little);
      lfh.setUint16(12, dosDate, Endian.little);
      lfh.setUint32(14, crc, Endian.little);
      lfh.setUint32(18, size, Endian.little);
      lfh.setUint32(22, size, Endian.little);
      lfh.setUint16(26, nameBytes.length, Endian.little);
      lfh.setUint16(28, 0, Endian.little);

      out.add(lfh.buffer.asUint8List());
      out.add(nameBytes);
      out.add(data);

      // Central Directory File Header (46 bytes + filename)
      final cdh = ByteData(46);
      cdh.setUint32(0, 0x02014b50, Endian.little);
      cdh.setUint16(4, 20, Endian.little);
      cdh.setUint16(6, 20, Endian.little);
      cdh.setUint16(8, 0x0800, Endian.little); // UTF-8 flag
      cdh.setUint16(10, 0, Endian.little); // STORE
      cdh.setUint16(12, dosTime, Endian.little);
      cdh.setUint16(14, dosDate, Endian.little);
      cdh.setUint32(16, crc, Endian.little);
      cdh.setUint32(20, size, Endian.little);
      cdh.setUint32(24, size, Endian.little);
      cdh.setUint16(28, nameBytes.length, Endian.little);
      cdh.setUint16(30, 0, Endian.little);
      cdh.setUint16(32, 0, Endian.little);
      cdh.setUint16(34, 0, Endian.little);
      cdh.setUint16(36, 0, Endian.little);
      cdh.setUint32(38, 0, Endian.little);
      cdh.setUint32(42, offset, Endian.little);

      centralDir.add(cdh.buffer.asUint8List());
      centralDir.add(nameBytes);

      offset += 30 + nameBytes.length + size;
      count++;
    }

    final cdBytes = centralDir.toBytes();
    out.add(cdBytes);

    // End of Central Directory Record (22 bytes)
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, count, Endian.little);
    eocd.setUint16(10, count, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);

    out.add(eocd.buffer.asUint8List());
    return out.toBytes();
  }
}
