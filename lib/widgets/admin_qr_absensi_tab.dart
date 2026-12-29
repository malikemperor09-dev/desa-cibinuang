import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/api_service.dart';
import '../services/file_export_service.dart';
import '../services/zip_builder.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Modul AdminFull: Manajemen QR Permanen Perangkat Desa + Sesi Kerja 12 Jam
/// & Rekapitulasi Kehadiran Harian/Bulanan + Export CSV.
///
/// Fitur Utama:
/// - Setiap perangkat desa memiliki 1 QR Unik Permanen (`CBNSTF.<qr_uid>.<secret>`) yang TIDAK berubah
///   setiap hari atau setiap 12 jam.
/// - Masa aktif 12 jam berlaku pada SESI KERJA, bukan pada QR.
/// - Pembuatan QR untuk 1 perangkat, beberapa perangkat terpilih, atau SELURUH perangkat sekaligus (tanpa batas hardcoded).
/// - Unduh kartu QR per perangkat dalam format PNG beresolusi tajam.
/// - Unduh SELURUH QR dalam satu arsip `.zip` siap distribusi.
/// - Cetak lembar kartu QR resmi perangkat desa.
/// - Aktifkan / Nonaktifkan QR atau Cabut & Terbitkan Ulang QR jika bocor/hilang.
class AdminQrAbsensiTab extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const AdminQrAbsensiTab({super.key, this.onDataChanged});

  @override
  State<AdminQrAbsensiTab> createState() => _AdminQrAbsensiTabState();
}

class _AdminQrAbsensiTabState extends State<AdminQrAbsensiTab> {
  String _subView = 'qr'; // 'qr' | 'rekap'

  // Permanent QR & 12h Work Session State
  List<Map<String, dynamic>> _perangkatList = [];
  List<Map<String, dynamic>> _recentWorkSessions = [];
  Map<String, dynamic> _settings = {
    'durasi_sesi_jam': 12,
    'jam_masuk_baku': '08:00',
    'toleransi_menit': 15,
  };
  final Set<int> _selectedUserIds = {};
  final TextEditingController _searchQrCtrl = TextEditingController();
  bool _isLoadingQr = true;
  bool _isGenerating = false;
  bool _isExportingZip = false;
  String? _qrError;
  Timer? _sessionTicker;

  // Rekap State
  String _rekapMode = 'harian'; // 'harian' | 'bulanan'
  late String _selectedDate;
  late String _selectedMonth;
  final TextEditingController _searchRekapCtrl = TextEditingController();
  final String _filterJabatan = '';
  final String _filterStatus = '';
  bool _isLoadingRekap = true;
  String? _rekapError;
  Map<String, dynamic> _rekapSummary = {};
  List<Map<String, dynamic>> _rekapRows = [];

  static const List<String> _managedStatuses = [
    'Hadir',
    'Terlambat',
    'Izin',
    'Sakit',
    'Cuti',
    'Dinas Luar',
    'Libur',
    'Belum Hadir',
  ];

  String _pad2(int n) => n.toString().padLeft(2, '0');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = '${now.year}-${_pad2(now.month)}-${_pad2(now.day)}';
    _selectedMonth = '${now.year}-${_pad2(now.month)}';

    if (ApiService.isAdmin) {
      _loadQrPerangkat();
    } else {
      _subView = 'rekap';
      _isLoadingQr = false;
    }
    _loadRekap();

    _sessionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _perangkatList.isEmpty) return;
      bool anyActive = false;
      for (final p in _perangkatList) {
        final ses = p['active_session'];
        if (ses is Map) {
          final rem = (ses['remaining_seconds'] as num?)?.toInt() ?? 0;
          if (rem > 0) {
            ses['remaining_seconds'] = rem - 1;
            anyActive = true;
          }
        }
      }
      if (anyActive) setState(() {});
    });
  }

  @override
  void dispose() {
    _sessionTicker?.cancel();
    _searchQrCtrl.dispose();
    _searchRekapCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, Color bg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: bg),
    );
  }

  Future<void> _loadQrPerangkat({bool silent = false}) async {
    if (!ApiService.isAdmin) return;
    if (!silent) {
      setState(() {
        _isLoadingQr = true;
        _qrError = null;
      });
    }
    try {
      final data = await ApiService.fetchAdminQrPerangkat();
      if (!mounted) return;
      final list = (data['perangkat'] is List)
          ? List<Map<String, dynamic>>.from(
              (data['perangkat'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map)),
            )
          : <Map<String, dynamic>>[];
      final recents = (data['recent_work_sessions'] is List)
          ? List<Map<String, dynamic>>.from(
              (data['recent_work_sessions'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map)),
            )
          : <Map<String, dynamic>>[];
      final cfg = data['settings'] is Map
          ? Map<String, dynamic>.from(data['settings'] as Map)
          : _settings;

      setState(() {
        _perangkatList = list;
        _recentWorkSessions = recents;
        _settings = cfg;
        _isLoadingQr = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _qrError = e.toString();
          _isLoadingQr = false;
        });
      }
    }
  }

  Future<void> _loadRekap() async {
    setState(() {
      _isLoadingRekap = true;
      _rekapError = null;
    });
    try {
      final data = await ApiService.fetchAbsensiRekap(
        mode: _rekapMode,
        tanggal: _selectedDate,
        bulan: _selectedMonth,
        query: _searchRekapCtrl.text,
        jabatan: _filterJabatan,
        status: _filterStatus,
      );
      if (!mounted) return;
      setState(() {
        _rekapSummary = data['summary'] is Map
            ? Map<String, dynamic>.from(data['summary'] as Map)
            : {};
        _rekapRows = (data['rows'] is List)
            ? List<Map<String, dynamic>>.from(
                (data['rows'] as List)
                    .map((e) => Map<String, dynamic>.from(e as Map)),
              )
            : [];
        _isLoadingRekap = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rekapError = e.toString();
        _isLoadingRekap = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filteredPerangkat {
    final q = _searchQrCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _perangkatList;
    return _perangkatList.where((p) {
      final nama = (p['full_name']?.toString() ?? '').toLowerCase();
      final jab = (p['jabatan']?.toString() ?? '').toLowerCase();
      final uname = (p['username']?.toString() ?? '').toLowerCase();
      return nama.contains(q) || jab.contains(q) || uname.contains(q);
    }).toList();
  }

  String _formatCountdown(int totalSec) {
    if (totalSec <= 0) return '00:00:00';
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _safeSlug(String raw) {
    return raw
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  /// Merender kartu QR resmi Perangkat Desa menjadi gambar PNG beresolusi tinggi (720x880 px)
  /// lengkap dengan nama perangkat, jabatan, ID QR, dan identitas Pemerintah Desa Cibinuang.
  Future<Uint8List> _renderOfficialQrCardPng(Map<String, dynamic> staff) async {
    final qrMap = Map<String, dynamic>.from(staff['qr'] as Map);
    final qrToken = qrMap['qr_token'].toString();
    final qrUid = qrMap['qr_uid'].toString();
    final nama = staff['full_name']?.toString() ?? '-';
    final jabatan = staff['jabatan']?.toString() ?? '-';

    const double w = 720;
    const double h = 880;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, w, h));

    // Background putih bersih + bingkai Forest Green & aksen Warm Sand
    final bgPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), bgPaint);

    final headerPaint = Paint()..color = const Color(0xFF173F35);
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, 138), headerPaint);

    final sandPaint = Paint()..color = const Color(0xFFD4AD70);
    canvas.drawRect(const Rect.fromLTWH(0, 138, w, 8), sandPaint);

    void drawCenteredText(
      String text,
      double y, {
      required double fontSize,
      required FontWeight weight,
      required Color color,
      double maxWidth = 640,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: weight,
            color: color,
            height: 1.25,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '...',
      )..layout(maxWidth: maxWidth);
      tp.paint(canvas, Offset((w - tp.width) / 2, y));
    }

    drawCenteredText(
      'PEMERINTAH DESA CIBINUANG',
      34,
      fontSize: 24,
      weight: FontWeight.w700,
      color: const Color(0xFFFFFFFF),
    );
    drawCenteredText(
      'Kecamatan Kuningan, Kabupaten Kuningan • Kartu QR Presensi Permanen',
      74,
      fontSize: 16,
      weight: FontWeight.w500,
      color: const Color(0xFFD4AD70),
    );

    // Render QR Code di tengah kartu (440x440)
    const double qrSize = 440;
    const double qrLeft = (w - qrSize) / 2;
    const double qrTop = 188;

    final qrBorder = Paint()
      ..color = const Color(0xFFE1E5DD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(qrLeft - 24, qrTop - 24, qrSize + 48, qrSize + 48),
        const Radius.circular(16),
      ),
      qrBorder,
    );

    final qrPainter = QrPainter(
      data: qrToken,
      version: QrVersions.auto,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF173F35),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF0E2922),
      ),
    );
    canvas.save();
    canvas.translate(qrLeft, qrTop);
    qrPainter.paint(canvas, const Size(qrSize, qrSize));
    canvas.restore();

    // Identitas Pemilik QR
    drawCenteredText(
      nama,
      686,
      fontSize: 28,
      weight: FontWeight.w700,
      color: const Color(0xFF16241F),
    );
    drawCenteredText(
      jabatan,
      730,
      fontSize: 20,
      weight: FontWeight.w600,
      color: const Color(0xFF173F35),
    );
    drawCenteredText(
      'ID QR: $qrUid  •  QR Permanen (Hanya berlaku untuk akun pemilik)',
      786,
      fontSize: 15,
      weight: FontWeight.w500,
      color: const Color(0xFF697B74),
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(w.toInt(), h.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _downloadSinglePng(Map<String, dynamic> staff) async {
    try {
      final pngBytes = await _renderOfficialQrCardPng(staff);
      final qrUid = (staff['qr'] as Map)['qr_uid'];
      final fname =
          'QR_Cibinuang_${_safeSlug(staff['full_name']?.toString() ?? 'Perangkat')}_$qrUid.png';
      final saved = await FileExportService.downloadBytes(
        bytes: pngBytes,
        filename: fname,
        mimeType: 'image/png',
      );
      _showSnack('Kartu QR PNG berhasil diunduh ($saved).', AppTheme.statusSuccess);
    } catch (e) {
      _showSnack('Gagal mengunduh PNG QR: $e', AppTheme.statusDanger);
    }
  }

  Future<void> _downloadAllQrsAsZip({bool onlySelected = false}) async {
    final candidates = _perangkatList.where((p) {
      if (p['has_qr'] != true || p['qr'] == null) return false;
      if (onlySelected && _selectedUserIds.isNotEmpty) {
        return _selectedUserIds.contains((p['user_id'] as num).toInt());
      }
      return true;
    }).toList();

    if (candidates.isEmpty) {
      _showSnack(
        'Belum ada QR yang tersedia untuk diunduh. Terbitkan QR terlebih dahulu.',
        AppTheme.statusWarning,
      );
      return;
    }

    setState(() => _isExportingZip = true);
    try {
      final archiveFiles = <String, Uint8List>{};
      for (final p in candidates) {
        final png = await _renderOfficialQrCardPng(p);
        final qrUid = (p['qr'] as Map)['qr_uid'];
        final fname =
            'QR_${_safeSlug(p['full_name']?.toString() ?? 'Perangkat')}_$qrUid.png';
        archiveFiles[fname] = png;
      }
      final zipBytes = ZipBuilder.createZip(archiveFiles);
      final zipName =
          'QR_Perangkat_Desa_Cibinuang_${candidates.length}_Pegawai.zip';
      await FileExportService.downloadBytes(
        bytes: zipBytes,
        filename: zipName,
        mimeType: 'application/zip',
      );
      if (!mounted) return;
      setState(() => _isExportingZip = false);
      _showSnack(
        'Arsip ZIP berisi ${candidates.length} kartu QR PNG berhasil diunduh.',
        AppTheme.statusSuccess,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExportingZip = false);
      _showSnack('Gagal membuat file ZIP: $e', AppTheme.statusDanger);
    }
  }

  Future<void> _printQrCards(List<Map<String, dynamic>> staffItems) async {
    final valid =
        staffItems.where((p) => p['has_qr'] == true && p['qr'] != null).toList();
    if (valid.isEmpty) {
      _showSnack('Pilih perangkat desa yang sudah memiliki QR untuk dicetak.',
          AppTheme.statusWarning);
      return;
    }

    if (!kIsWeb) {
      await _downloadAllQrsAsZip();
      return;
    }

    final cardsHtml = StringBuffer();
    for (final p in valid) {
      final png = await _renderOfficialQrCardPng(p);
      final b64 = base64Encode(png);
      cardsHtml.writeln(
        '<div class="card"><img src="data:image/png;base64,$b64" alt="QR"/></div>',
      );
    }

    final doc = '''
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="UTF-8">
<title>Cetak Kartu QR Permanen — Pemerintah Desa Cibinuang</title>
<style>
  body { font-family: Arial, sans-serif; background: #f8f7f2; margin: 16px; }
  .toolbar { margin-bottom: 16px; padding: 12px 16px; background: #173F35; color: #fff; border-radius: 8px; display: flex; justify-content: space-between; align-items: center; }
  .toolbar button { background: #D4AD70; color: #0E2922; border: none; padding: 10px 18px; font-weight: bold; border-radius: 6px; cursor: pointer; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); gap: 18px; }
  .card { background: #fff; border: 1px solid #ccc; border-radius: 8px; padding: 8px; page-break-inside: avoid; }
  .card img { width: 100%; height: auto; display: block; }
  @media print { .toolbar { display: none; } body { background: #fff; margin: 0; } }
</style>
</head>
<body>
  <div class="toolbar">
    <span>Lembar Cetak Kartu QR Permanen Perangkat Desa Cibinuang (${valid.length} Kartu)</span>
    <button onclick="window.print()">Cetak Sekarang (Print)</button>
  </div>
  <div class="grid">$cardsHtml</div>
  <script>setTimeout(() => window.print(), 500);</script>
</body>
</html>
''';
    await FileExportService.printHtmlDocument(doc);
  }

  Future<void> _generateQrs({
    int? singleUserId,
    bool generateAll = false,
    bool regenerate = false,
  }) async {
    setState(() => _isGenerating = true);
    try {
      final res = await ApiService.generatePermanentQrPerangkat(
        userId: singleUserId,
        userIds: (!generateAll && singleUserId == null)
            ? _selectedUserIds.toList()
            : null,
        all: generateAll,
        regenerate: regenerate,
      );
      if (!mounted) return;
      setState(() => _isGenerating = false);
      _showSnack(
        res['message']?.toString() ?? 'QR Permanen berhasil dibuat.',
        AppTheme.statusSuccess,
      );
      await _loadQrPerangkat();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  void _showQrPreviewDialog(Map<String, dynamic> staff) {
    final qrMap = Map<String, dynamic>.from(staff['qr'] as Map);
    final qrToken = qrMap['qr_token'].toString();
    final qrUid = qrMap['qr_uid'].toString();
    final isActive = qrMap['is_active'] == true;
    final ses = staff['active_session'] is Map
        ? Map<String, dynamic>.from(staff['active_session'] as Map)
        : null;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    staff['full_name']?.toString() ?? '-',
                    style: AppTheme.cardTitle(
                        size: 18.5, color: AppTheme.forestGreen),
                  ),
                ),
                StatusPill(label: isActive ? 'Aktif' : 'Nonaktif'),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${staff['jabatan']} • Username Login: ${staff['username']}',
              style: AppTheme.caption(size: 12.5, color: AppTheme.inkSecondary),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.white,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: AppTheme.borderSubtle),
                    boxShadow: AppTheme.softShadow(opacity: 0.08),
                  ),
                  child: Column(
                    children: [
                      QrImageView(
                        data: qrToken,
                        version: QrVersions.auto,
                        size: 230,
                        backgroundColor: AppTheme.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppTheme.forestGreen,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppTheme.deepForest,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'ID QR Permanen: $qrUid',
                        style: AppTheme.label(
                            size: 12.5, color: AppTheme.forestGreen),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'QR ini bersifat TETAP (tidak berubah setiap hari/12 jam) dan hanya dapat dipindai oleh akun pemilik di atas.',
                        style:
                            AppTheme.caption(size: 11.5, color: AppTheme.inkMuted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                if (ses != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.statusSuccessBg,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    ),
                    child: Text(
                      'Sesi Kerja Aktif (${ses['durasi_jam']} Jam)\n'
                      'Mulai: ${ses['waktu_mulai']}\n'
                      'Berakhir: ${ses['waktu_berakhir']}',
                      style: AppTheme.caption(
                        size: 12,
                        color: AppTheme.statusSuccess,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      style: AppTheme.primaryButtonStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 10),
                      ),
                      onPressed: () => _downloadSinglePng(staff),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Unduh PNG'),
                    ),
                    OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 10),
                      ),
                      onPressed: () => _printQrCards([staff]),
                      icon: const Icon(Icons.print_outlined, size: 16),
                      label: const Text('Cetak Kartu'),
                    ),
                    OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 10),
                      ),
                      onPressed: () async {
                        final shareInfo =
                            'Kartu QR Presensi Permanen Desa Cibinuang\n'
                            'Nama: ${staff['full_name']}\n'
                            'Jabatan: ${staff['jabatan']}\n'
                            'Username Login: ${staff['username']}\n'
                            'ID QR: $qrUid';
                        await Clipboard.setData(ClipboardData(text: shareInfo));
                        _showSnack(
                          'Info identitas QR disalin. Unduh PNG untuk dikirim ke WhatsApp perangkat.',
                          AppTheme.forestGreen,
                        );
                      },
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: const Text('Salin Info Kirim'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final confirm = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Cabut & Buat Ulang QR Baru?'),
                  content: Text(
                    'Gunakan fitur ini hanya jika QR milik ${staff['full_name']} hilang atau bocor. QR lama tidak akan bisa dipakai lagi dan diganti QR permanen baru.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Batal'),
                    ),
                    ElevatedButton(
                      style: AppTheme.primaryButtonStyle(
                          backgroundColor: AppTheme.statusWarning),
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Cabut & Terbitkan Baru'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await _generateQrs(
                  singleUserId: (staff['user_id'] as num).toInt(),
                  regenerate: true,
                );
              }
            },
            child: const Text(
              'Cabut / Ganti QR Baru',
              style: TextStyle(color: AppTheme.statusWarning),
            ),
          ),
          ElevatedButton(
            style: AppTheme.primaryButtonStyle(),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showSessionSettingsDialog() {
    final durasiCtrl = TextEditingController(
        text: '${_settings['durasi_sesi_jam'] ?? 12}');
    final jamCtrl = TextEditingController(
        text: _settings['jam_masuk_baku']?.toString() ?? '08:00');
    final tolCtrl = TextEditingController(
        text: '${_settings['toleransi_menit'] ?? 15}');
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            'Pengaturan Sesi Kerja Absensi',
            style: AppTheme.cardTitle(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Masa berlaku ditetapkan pada SESI KERJA (bukan pada QR). Setelah durasi sesi habis, perangkat desa memindai QR permanen yang sama untuk memulai sesi kerja baru.',
                  style: AppTheme.caption(size: 12.5, color: AppTheme.inkSecondary),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: durasiCtrl,
                  keyboardType: TextInputType.number,
                  decoration: AppTheme.inputDecoration(
                    label: 'Durasi Sesi Kerja Maksimal (Jam) — Standar 12 Jam',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: jamCtrl,
                  decoration: AppTheme.inputDecoration(
                    label: 'Jam Masuk Kerja Baku (HH:MM)',
                    hint: '08:00',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tolCtrl,
                  keyboardType: TextInputType.number,
                  decoration: AppTheme.inputDecoration(
                    label: 'Toleransi Keterlambatan (Menit)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: saving
                  ? null
                  : () async {
                      setStateDialog(() => saving = true);
                      try {
                        final d = int.tryParse(durasiCtrl.text.trim()) ?? 12;
                        final t = int.tryParse(tolCtrl.text.trim()) ?? 15;
                        await ApiService.updateWorkSessionSettings(
                          durasiSesiJam: d,
                          jamMasukBaku: jamCtrl.text,
                          toleransiMenit: t,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _showSnack(
                          'Pengaturan sesi kerja ($d jam) berhasil disimpan.',
                          AppTheme.statusSuccess,
                        );
                        _loadQrPerangkat();
                      } catch (e) {
                        setStateDialog(() => saving = false);
                        _showSnack(e.toString(), AppTheme.statusDanger);
                      }
                    },
              child: const Text('Simpan Konfigurasi'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      durasiCtrl.dispose();
      jamCtrl.dispose();
      tolCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 640;

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (ApiService.isAdmin)
                    _subNavButton(
                      keyName: 'qr',
                      icon: Icons.qr_code_2_rounded,
                      label: 'Manajemen QR Perangkat Desa',
                    ),
                  _subNavButton(
                    keyName: 'rekap',
                    icon: Icons.fact_check_outlined,
                    label: 'Rekap Kehadiran & Sesi Kerja',
                  ),
                ],
              ),
              if (ApiService.isAdmin && _subView == 'qr')
                OutlinedButton.icon(
                  style: AppTheme.secondaryOutlineStyle(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  ),
                  onPressed: _showSessionSettingsDialog,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(
                      'Durasi Sesi: ${_settings['durasi_sesi_jam'] ?? 12} Jam'),
                ),
            ],
          ),
          const Divider(height: 28),
          if (_subView == 'qr' && ApiService.isAdmin)
            _buildPermanentQrManager(context)
          else
            _buildRekapView(context),
        ],
      ),
    );
  }

  Widget _subNavButton({
    required String keyName,
    required IconData icon,
    required String label,
  }) {
    final active = _subView == keyName;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () {
        setState(() => _subView = keyName);
        if (keyName == 'qr') {
          _loadQrPerangkat();
        } else {
          _loadRekap();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppTheme.forestGreen : AppTheme.cream,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(
            color: active ? AppTheme.forestGreen : AppTheme.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? AppTheme.warmSand : AppTheme.forestGreen,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTheme.label(
                size: 13,
                color: active ? AppTheme.white : AppTheme.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== VIEW 1: MANAJEMEN QR PERMANEN PERANGKAT DESA ====================
  Widget _buildPermanentQrManager(BuildContext context) {
    if (_isLoadingQr) {
      return const LoadingStatePanel(
          label: 'Memuat daftar QR Permanen & Sesi Kerja Perangkat Desa...');
    }
    if (_qrError != null) {
      return ApiErrorPanel(message: _qrError!, onRetry: _loadQrPerangkat);
    }

    final filtered = _filteredPerangkat;
    final totalQrReady =
        _perangkatList.where((p) => p['has_qr'] == true).length;
    final totalActiveWorkSessions =
        _perangkatList.where((p) => p['active_session'] != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Banner Konsep QR Permanen + Tombol Aksi Massal (1 Klik Semua, Terpilih, ZIP, Cetak)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.sageGreen.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.sageBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sistem QR Unik Permanen Per Perangkat Desa (Sesi Kerja ${_settings['durasi_sesi_jam'] ?? 12} Jam)',
                style:
                    AppTheme.cardTitle(size: 16.5, color: AppTheme.forestGreen),
              ),
              const SizedBox(height: 4),
              Text(
                'Setiap perangkat desa memiliki satu QR unik yang bersifat tetap (tidak berubah setiap hari/12 jam). Ketika perangkat memindai QR miliknya, sistem mencatat absensi dan membuka sesi kerja ${_settings['durasi_sesi_jam'] ?? 12} jam. Setelah sesi berakhir, QR yang sama tetap berlaku untuk sesi berikutnya.',
                style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    style: AppTheme.primaryButtonStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 11),
                    ),
                    onPressed: _isGenerating
                        ? null
                        : () => _generateQrs(generateAll: true),
                    icon: const Icon(Icons.auto_awesome_mosaic_outlined,
                        size: 17),
                    label: Text(
                      'Buat QR Semua Perangkat (${_perangkatList.length})',
                    ),
                  ),
                  if (_selectedUserIds.isNotEmpty)
                    ElevatedButton.icon(
                      style: AppTheme.warmSandButtonStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                      ),
                      onPressed: _isGenerating
                          ? null
                          : () => _generateQrs(generateAll: false),
                      icon: const Icon(Icons.checklist_rounded, size: 17),
                      label: Text(
                          'Buat QR Terpilih (${_selectedUserIds.length})'),
                    ),
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                    ),
                    onPressed: (_isExportingZip || totalQrReady == 0)
                        ? null
                        : () => _downloadAllQrsAsZip(
                              onlySelected: _selectedUserIds.isNotEmpty,
                            ),
                    icon: const Icon(Icons.folder_zip_outlined, size: 17),
                    label: Text(
                      _isExportingZip
                          ? 'Menyiapkan ZIP...'
                          : (_selectedUserIds.isNotEmpty
                              ? 'Unduh ZIP Terpilih'
                              : 'Unduh Semua QR (.ZIP)'),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                    ),
                    onPressed: totalQrReady == 0
                        ? null
                        : () {
                            final targets = _selectedUserIds.isNotEmpty
                                ? _perangkatList
                                    .where((p) => _selectedUserIds
                                        .contains((p['user_id'] as num).toInt()))
                                    .toList()
                                : _perangkatList;
                            _printQrCards(targets);
                          },
                    icon: const Icon(Icons.print_outlined, size: 17),
                    label: const Text('Cetak Lembar QR'),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Ringkasan Metrik & Pencarian Nama Perangkat
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: TextField(
                controller: _searchQrCtrl,
                onChanged: (_) => setState(() {}),
                decoration: AppTheme.inputDecoration(
                  label: 'Filter nama, jabatan, atau username...',
                  prefixIcon: Icons.search_rounded,
                ),
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _miniStatChip(
                    'Total Perangkat', '${_perangkatList.length}', AppTheme.forestGreen),
                _miniStatChip(
                    'QR Terbit', '$totalQrReady', AppTheme.statusInfo),
                _miniStatChip('Sesi Kerja Aktif', '$totalActiveWorkSessions',
                    AppTheme.statusSuccess),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedUserIds.length == filtered.length) {
                        _selectedUserIds.clear();
                      } else {
                        _selectedUserIds.addAll(
                          filtered.map((e) => (e['user_id'] as num).toInt()),
                        );
                      }
                    });
                  },
                  child: Text(
                    _selectedUserIds.length == filtered.length &&
                            filtered.isNotEmpty
                        ? 'Batal Pilih Semua'
                        : 'Pilih Semua',
                  ),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Daftar Perangkat Desa + Status QR Permanen + Status Sesi Kerja 12 Jam
        ...filtered.map(_buildOfficialQrRow),

        if (_recentWorkSessions.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Riwayat Sesi Kerja & Pemindaian QR Terbaru',
            style: AppTheme.cardTitle(size: 16.5, color: AppTheme.forestGreen),
          ),
          const SizedBox(height: 10),
          ..._recentWorkSessions.take(10).map((s) {
            final active = s['is_active'] == 1 || s['is_active'] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppTheme.cream,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['full_name'] ?? '-'} • ${s['jabatan'] ?? '-'}',
                        style: AppTheme.cardTitle(
                            size: 13.8, color: AppTheme.inkPrimary),
                      ),
                      Text(
                        'ID Sesi: ${s['session_uid']} • Mulai: ${s['waktu_mulai']} • Berakhir: ${s['waktu_berakhir']}',
                        style: AppTheme.caption(size: 11.8),
                      ),
                    ],
                  ),
                  StatusPill(label: active ? 'Aktif' : 'Selesai'),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _miniStatChip(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Text(
        '$label: $val',
        style: AppTheme.label(size: 12, color: color),
      ),
    );
  }

  Widget _buildOfficialQrRow(Map<String, dynamic> p) {
    final userId = (p['user_id'] as num).toInt();
    final isSelected = _selectedUserIds.contains(userId);
    final hasQr = p['has_qr'] == true && p['qr'] is Map;
    final qrMap =
        hasQr ? Map<String, dynamic>.from(p['qr'] as Map) : <String, dynamic>{};
    final qrActive = qrMap['is_active'] == true;
    final ses = p['active_session'] is Map
        ? Map<String, dynamic>.from(p['active_session'] as Map)
        : null;
    final remSec = (ses?['remaining_seconds'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.sageGreen.withValues(alpha: 0.45)
            : AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
          color: isSelected ? AppTheme.forestGreen : AppTheme.borderSubtle,
        ),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: isSelected,
                activeColor: AppTheme.forestGreen,
                onChanged: (v) {
                  setState(() {
                    if (v == true) {
                      _selectedUserIds.add(userId);
                    } else {
                      _selectedUserIds.remove(userId);
                    }
                  });
                },
              ),
              if (hasQr)
                GestureDetector(
                  onTap: () => _showQrPreviewDialog(p),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.white,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: QrImageView(
                      data: qrMap['qr_token'].toString(),
                      size: 56,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                )
              else
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.cream,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: const Icon(Icons.qr_code_2_rounded,
                      color: AppTheme.inkMuted, size: 28),
                ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          p['full_name']?.toString() ?? '-',
                          style: AppTheme.cardTitle(
                              size: 15.5, color: AppTheme.inkPrimary),
                        ),
                        StatusPill(
                          label: !hasQr
                              ? 'Belum Ada QR'
                              : (qrActive ? 'Aktif' : 'Nonaktif'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${p['jabatan'] ?? '-'} • Login: ${p['username']}',
                      style: AppTheme.caption(
                          size: 12.2, color: AppTheme.inkSecondary),
                    ),
                    if (hasQr)
                      Text(
                        'ID QR Permanen: ${qrMap['qr_uid']}',
                        style: AppTheme.caption(
                          size: 11.8,
                          color: AppTheme.forestGreen,
                          weight: FontWeight.w600,
                        ),
                      ),
                    if (ses != null && remSec > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Sesi Kerja Aktif: Mulai ${ses['waktu_mulai']} s/d ${ses['waktu_berakhir']} (Sisa ${_formatCountdown(remSec)})',
                          style: AppTheme.caption(
                            size: 11.8,
                            color: AppTheme.statusSuccess,
                            weight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Status Sesi Kerja: Tidak sedang dalam sesi aktif (Siap scan)',
                          style: AppTheme.caption(
                              size: 11.5, color: AppTheme.inkMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Tombol Aksi Per Perangkat
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!hasQr)
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  ),
                  onPressed: _isGenerating
                      ? null
                      : () => _generateQrs(singleUserId: userId),
                  icon: const Icon(Icons.qr_code_rounded, size: 16),
                  label: const Text('Buat QR Permanen'),
                )
              else ...[
                OutlinedButton.icon(
                  style: AppTheme.secondaryOutlineStyle(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  ),
                  onPressed: () => _showQrPreviewDialog(p),
                  icon: const Icon(Icons.visibility_outlined, size: 15),
                  label: const Text('Preview / Cetak'),
                ),
                OutlinedButton.icon(
                  style: AppTheme.secondaryOutlineStyle(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  ),
                  onPressed: () => _downloadSinglePng(p),
                  icon: const Icon(Icons.download_rounded, size: 15),
                  label: const Text('PNG'),
                ),
                OutlinedButton(
                  style: AppTheme.secondaryOutlineStyle(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    borderColor: qrActive
                        ? AppTheme.statusWarning
                        : AppTheme.statusSuccess,
                    foregroundColor: qrActive
                        ? AppTheme.statusWarning
                        : AppTheme.statusSuccess,
                  ),
                  onPressed: () async {
                    try {
                      await ApiService.togglePermanentQrStatus(
                        qrId: (qrMap['id'] as num).toInt(),
                        isActive: !qrActive,
                      );
                      _showSnack(
                        !qrActive
                            ? 'QR milik ${p['full_name']} diaktifkan.'
                            : 'QR milik ${p['full_name']} dinonaktifkan.',
                        AppTheme.statusSuccess,
                      );
                      _loadQrPerangkat(silent: true);
                    } catch (e) {
                      _showSnack(e.toString(), AppTheme.statusDanger);
                    }
                  },
                  child: Text(qrActive ? 'Nonaktifkan' : 'Aktifkan'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ==================== VIEW 2: REKAPITULASI KEHADIRAN HARIAN & BULANAN ====================
  void _showManageStatusDialog(Map<String, dynamic> staffRow) {
    if (!ApiService.isAdmin) return;
    String chosenStatus =
        staffRow['status_kehadiran']?.toString() ?? 'Belum Hadir';
    if (!_managedStatuses.contains(chosenStatus)) chosenStatus = 'Izin';
    final ketCtrl =
        TextEditingController(text: staffRow['keterangan']?.toString() ?? '');
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            'Atur Status Kehadiran Perangkat',
            style: AppTheme.cardTitle(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${staffRow['full_name']} • ${staffRow['jabatan']}\nTanggal: $_selectedDate',
                  style:
                      AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: chosenStatus,
                  dropdownColor: AppTheme.white,
                  decoration: AppTheme.inputDecoration(
                      label: 'Status Kehadiran / Keterangan Dinas'),
                  items: _managedStatuses
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setStateDialog(() => chosenStatus = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ketCtrl,
                  maxLines: 2,
                  decoration: AppTheme.inputDecoration(
                      label: 'Catatan (Izin, Cuti, Dinas Luar, dll.)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: saving
                  ? null
                  : () async {
                      setStateDialog(() => saving = true);
                      try {
                        await ApiService.updateDailyAttendanceStatus(
                          userId: (staffRow['user_id'] as num).toInt(),
                          tanggal: _selectedDate,
                          status: chosenStatus,
                          keterangan: ketCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _showSnack('Status kehadiran diperbarui.',
                            AppTheme.statusSuccess);
                        _loadRekap();
                      } catch (e) {
                        setStateDialog(() => saving = false);
                        _showSnack(e.toString(), AppTheme.statusDanger);
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    ).whenComplete(ketCtrl.dispose);
  }

  Future<void> _handleExportCsv() async {
    try {
      final csv = await ApiService.exportAbsensiRekapCsv(
        mode: _rekapMode,
        tanggal: _selectedDate,
        bulan: _selectedMonth,
        query: _searchRekapCtrl.text,
        jabatan: _filterJabatan,
        status: _filterStatus,
      );
      final fname = _rekapMode == 'bulanan'
          ? 'Rekap_Bulanan_Absensi_$_selectedMonth.csv'
          : 'Rekap_Harian_Absensi_$_selectedDate.csv';
      await FileExportService.downloadBytes(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        filename: fname,
        mimeType: 'text/csv',
      );
      _showSnack('Laporan CSV berhasil diunduh ($fname).', AppTheme.statusSuccess);
    } catch (e) {
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  Widget _buildRekapView(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Rekap Harian'),
                  selected: _rekapMode == 'harian',
                  onSelected: (_) {
                    setState(() => _rekapMode = 'harian');
                    _loadRekap();
                  },
                ),
                ChoiceChip(
                  label: const Text('Rekap Bulanan'),
                  selected: _rekapMode == 'bulanan',
                  onSelected: (_) {
                    setState(() => _rekapMode = 'bulanan');
                    _loadRekap();
                  },
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_rekapMode == 'harian')
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate:
                            DateTime.tryParse(_selectedDate) ?? DateTime.now(),
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setState(() {
                          _selectedDate =
                              '${picked.year}-${_pad2(picked.month)}-${_pad2(picked.day)}';
                        });
                        _loadRekap();
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 15),
                    label: Text('Tanggal: $_selectedDate'),
                  ),
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(),
                  onPressed: _handleExportCsv,
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Unduh CSV'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchRekapCtrl,
                onSubmitted: (_) => _loadRekap(),
                decoration: AppTheme.inputDecoration(
                  label: 'Filter nama perangkat...',
                  prefixIcon: Icons.search_rounded,
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: _loadRekap,
              child: const Text('Terapkan'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_rekapMode == 'harian' && _rekapSummary.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _miniStatChip('Hadir', '${_rekapSummary['hadir'] ?? 0}',
                    AppTheme.statusSuccess),
                _miniStatChip('Terlambat', '${_rekapSummary['terlambat'] ?? 0}',
                    AppTheme.statusWarning),
                _miniStatChip(
                    'Izin/Cuti/Dinas',
                    '${_rekapSummary['izin_cuti_dinas'] ?? 0}',
                    AppTheme.statusInfo),
                _miniStatChip(
                    'Belum Scan',
                    '${_rekapSummary['belum_hadir'] ?? 0}',
                    AppTheme.inkSecondary),
              ],
            ),
          ),
        if (_isLoadingRekap)
          const LoadingStatePanel(label: 'Memuat rekap kehadiran...')
        else if (_rekapError != null)
          ApiErrorPanel(message: _rekapError!, onRetry: _loadRekap)
        else if (_rekapRows.isEmpty)
          const EmptyStatePanel(
            icon: Icons.event_busy_outlined,
            title: 'Tidak Ada Data Rekap',
            subtitle: 'Belum ada catatan pada filter yang dipilih.',
          )
        else
          ..._rekapRows.map((r) {
            if (_rekapMode == 'bulanan') {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r['full_name']?.toString() ?? '-',
                          style: AppTheme.cardTitle(size: 15),
                        ),
                        Text(
                          '${r['jabatan'] ?? '-'} • Bulan ${r['bulan']}',
                          style: AppTheme.caption(size: 12),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        _miniStatChip('Hadir', '${r['total_hadir'] ?? 0}',
                            AppTheme.statusSuccess),
                        _miniStatChip('Terlambat', '${r['terlambat'] ?? 0}',
                            AppTheme.statusWarning),
                        _miniStatChip(
                            'Izin/Cuti/Dinas',
                            '${(r['izin'] ?? 0) + (r['sakit'] ?? 0) + (r['cuti'] ?? 0) + (r['dinas_luar'] ?? 0)}',
                            AppTheme.statusInfo),
                      ],
                    ),
                  ],
                ),
              );
            }

            final st = r['status_kehadiran']?.toString() ?? 'Belum Hadir';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cream,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r['full_name']?.toString() ?? '-',
                        style: AppTheme.cardTitle(size: 15),
                      ),
                      Text(
                        '${r['jabatan'] ?? '-'} • Masuk: ${r['waktu_masuk'] ?? '-'} • Metode: ${r['metode'] ?? '-'}',
                        style: AppTheme.caption(size: 12),
                      ),
                      if ((r['keterangan']?.toString() ?? '').isNotEmpty)
                        Text(
                          'Catatan: ${r['keterangan']}',
                          style: AppTheme.caption(
                              size: 11.8, color: AppTheme.forestGreen),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusPill(label: st),
                      if (ApiService.isAdmin)
                        OutlinedButton(
                          style: AppTheme.secondaryOutlineStyle(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                          ),
                          onPressed: () => _showManageStatusDialog(r),
                          child: const Text('Ubah Status'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
