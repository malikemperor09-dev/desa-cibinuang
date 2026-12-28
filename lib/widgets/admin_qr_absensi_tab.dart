import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

/// Modul AdminFull: Kelola Sesi QR Code Absensi (8-12 jam, rotasi token anti-screenshot, countdown server)
/// & Rekapitulasi Kehadiran Seluruh Perangkat Desa (Harian, Bulanan, Kelola Izin/Cuti/Dinas Luar, Export CSV).
class AdminQrAbsensiTab extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const AdminQrAbsensiTab({super.key, this.onDataChanged});

  @override
  State<AdminQrAbsensiTab> createState() => _AdminQrAbsensiTabState();
}

class _AdminQrAbsensiTabState extends State<AdminQrAbsensiTab> {
  String _subView = 'qr'; // 'qr' | 'rekap'

  // QR Session State
  Map<String, dynamic>? _activeSession;
  List<Map<String, dynamic>> _recentSessions = [];
  bool _isLoadingQr = true;
  bool _isCreatingQr = false;
  String? _qrError;
  int _selectedDurationHours = 8; // Default 8 jam (8..12)
  String _selectedJenis = 'MASUK';
  int _remainingSeconds = 0;
  int _rotatesInSeconds = 0;
  Timer? _countdownTimer;

  // Rekap State
  String _rekapMode = 'harian'; // 'harian' | 'bulanan'
  late String _selectedDate;
  late String _selectedMonth;
  final TextEditingController _searchRekapCtrl = TextEditingController();
  String _filterJabatan = '';
  String _filterStatus = '';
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
      _loadQrSession();
    } else {
      _subView = 'rekap';
      _isLoadingQr = false;
    }
    _loadRekap();
    _startCountdownTicker();
  }

  void _startCountdownTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _activeSession == null) return;
      if (_remainingSeconds > 0) {
        setState(() {
          _remainingSeconds--;
          if (_rotatesInSeconds > 0) {
            _rotatesInSeconds--;
          }
        });
        // Saat slot rotasi token 60 detik habis, ambil token QR baru dari server agar anti-screenshot bekerja mulus
        if (_rotatesInSeconds <= 0 && _remainingSeconds > 0) {
          _loadQrSession(silent: true);
        }
        // Saat masa aktif berakhir, sinkronkan status kedaluwarsa dari server
        if (_remainingSeconds <= 0) {
          _loadQrSession(silent: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _searchRekapCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQrSession({bool silent = false}) async {
    if (!ApiService.isAdmin) return;
    if (!silent) {
      setState(() {
        _isLoadingQr = true;
        _qrError = null;
      });
    }
    try {
      final data = await ApiService.fetchActiveQrSession();
      if (!mounted) return;
      final active = data['active_session'] is Map
          ? Map<String, dynamic>.from(data['active_session'] as Map)
          : null;
      final recents = (data['recent_sessions'] is List)
          ? List<Map<String, dynamic>>.from(
              (data['recent_sessions'] as List)
                  .map((e) => Map<String, dynamic>.from(e as Map)),
            )
          : <Map<String, dynamic>>[];

      setState(() {
        _activeSession = active;
        _recentSessions = recents;
        _remainingSeconds = (active?['remaining_seconds'] as num?)?.toInt() ?? 0;
        _rotatesInSeconds =
            (active?['rotates_in_seconds'] as num?)?.toInt() ?? 0;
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

  void _showSnack(String msg, Color bg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: bg),
    );
  }

  Future<void> _handleCreateQrSession() async {
    setState(() => _isCreatingQr = true);
    try {
      await ApiService.createQrSession(
        jenis: _selectedJenis,
        durasiJam: _selectedDurationHours,
        judulSesi: 'Presensi $_selectedJenis Perangkat Desa Cibinuang',
      );
      if (!mounted) return;
      setState(() => _isCreatingQr = false);
      _showSnack(
        'Sesi QR Absensi $_selectedJenis ($_selectedDurationHours jam) telah aktif.',
        AppTheme.statusSuccess,
      );
      await _loadQrSession();
      widget.onDataChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCreatingQr = false);
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  Future<void> _handleEndSession(int sessionId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Akhiri Sesi QR Absensi?',
          style: AppTheme.cardTitle(size: 18, color: AppTheme.inkPrimary),
        ),
        content: Text(
          'Setelah diakhiri, QR Code ini langsung dinyatakan kedaluwarsa di server dan tidak dapat dipindai lagi oleh perangkat desa.',
          style: AppTheme.body(size: 14, color: AppTheme.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: AppTheme.primaryButtonStyle(
                backgroundColor: AppTheme.statusDanger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Akhiri Sesi Sekarang'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ApiService.endQrSession(sessionId);
      _showSnack('Sesi QR Absensi telah diakhiri.', AppTheme.statusSuccess);
      await _loadQrSession();
      await _loadRekap();
      widget.onDataChanged?.call();
    } catch (e) {
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  String _formatCountdown(int totalSec) {
    if (totalSec <= 0) return '00:00:00';
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatEpochToLocalTime(dynamic epochSec) {
    final sec = (epochSec as num?)?.toInt();
    if (sec == null || sec <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(sec * 1000);
    return '${_pad2(dt.day)}/${_pad2(dt.month)}/${dt.year} ${_pad2(dt.hour)}:${_pad2(dt.minute)} WIB';
  }

  void _showManageStatusDialog(Map<String, dynamic> staffRow) {
    if (!ApiService.isAdmin) {
      _showSnack(
          'Hanya Administrator yang dapat mengubah status kehadiran/izin perangkat.',
          AppTheme.statusWarning);
      return;
    }

    String chosenStatus =
        staffRow['status_kehadiran']?.toString() ?? 'Belum Hadir';
    if (!_managedStatuses.contains(chosenStatus)) {
      chosenStatus = 'Izin';
    }
    final ketCtrl = TextEditingController(
      text: staffRow['keterangan']?.toString() ?? '',
    );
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
            child: SingleChildScrollView(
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
                      label: 'Status Kehadiran / Keterangan Dinas',
                    ),
                    items: _managedStatuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setStateDialog(() => chosenStatus = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ketCtrl,
                    maxLines: 2,
                    decoration: AppTheme.inputDecoration(
                      label: 'Catatan / Alasan (Izin, Cuti, Dinas Luar, dll.)',
                      hint: 'Contoh: Tugas koordinasi di Kecamatan Kuningan',
                    ),
                  ),
                ],
              ),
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
                        _showSnack(
                          'Status kehadiran berhasil diperbarui.',
                          AppTheme.statusSuccess,
                        );
                        _loadRekap();
                      } catch (e) {
                        setStateDialog(() => saving = false);
                        _showSnack(e.toString(), AppTheme.statusDanger);
                      }
                    },
              child: const Text('Simpan Status'),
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
      if (!mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Export Laporan Rekap Absensi (CSV)',
            style: AppTheme.cardTitle(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Salin data CSV berikut atau unduh langsung untuk dibuka di Microsoft Excel / Google Sheets:',
                  style:
                      AppTheme.body(size: 13.2, color: AppTheme.inkSecondary),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 220),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.cream,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      csv,
                      style: AppTheme.caption(
                        size: 12,
                        color: AppTheme.inkPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final uri = Uri.dataFromString(
                  csv,
                  mimeType: 'text/csv',
                  encoding: utf8,
                );
                await launchUrl(uri);
              },
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Buka / Unduh CSV'),
            ),
            ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: csv));
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _showSnack(
                    'Laporan CSV disalin ke clipboard.', AppTheme.statusSuccess);
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Salin CSV'),
            ),
          ],
        ),
      );
    } catch (e) {
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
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
          // Sub-menu Switcher: Kelola QR Absensi vs Rekap Kehadiran Perangkat
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (ApiService.isAdmin)
                _subNavButton(
                  keyName: 'qr',
                  icon: Icons.qr_code_2_rounded,
                  label: 'Kelola QR Absensi',
                ),
              _subNavButton(
                keyName: 'rekap',
                icon: Icons.fact_check_outlined,
                label: 'Rekap Kehadiran Perangkat',
              ),
            ],
          ),
          const Divider(height: 28),
          if (_subView == 'qr' && ApiService.isAdmin)
            _buildQrSessionManager(context)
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
          _loadQrSession();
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

  // ==================== VIEW 1: KELOLA QR ABSENSI ====================
  Widget _buildQrSessionManager(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 900;

    if (_isLoadingQr) {
      return const LoadingStatePanel(label: 'Memuat status sesi QR Absensi...');
    }
    if (_qrError != null) {
      return ApiErrorPanel(message: _qrError!, onRetry: _loadQrSession);
    }

    final activePanel = _activeSession != null &&
            _activeSession!['is_active'] == true &&
            _remainingSeconds > 0
        ? _buildActiveQrDisplay(_activeSession!)
        : _buildNoActiveQrPlaceholder();

    final generatorForm = _buildCreateQrPanel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: activePanel),
              const SizedBox(width: 24),
              Expanded(flex: 5, child: generatorForm),
            ],
          )
        else ...[
          activePanel,
          const SizedBox(height: 20),
          generatorForm,
        ],
        if (_recentSessions.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Riwayat Sesi QR Terakhir',
            style: AppTheme.cardTitle(size: 16.5, color: AppTheme.inkPrimary),
          ),
          const SizedBox(height: 12),
          ..._recentSessions.take(4).map((s) {
            final active = s['is_active'] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                        '${s['judul_sesi']} (${s['durasi_jam']} Jam)',
                        style: AppTheme.cardTitle(
                            size: 14, color: AppTheme.inkPrimary),
                      ),
                      Text(
                        'Kode: ${s['session_code']} • Dibuat: ${s['created_at']}',
                        style: AppTheme.caption(size: 12),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${s['hadir_count'] ?? 0} Perangkat Scan',
                        style: AppTheme.label(
                            size: 12, color: AppTheme.forestGreen),
                      ),
                      StatusPill(label: active ? 'Aktif' : 'Selesai'),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildActiveQrDisplay(Map<String, dynamic> session) {
    final qrToken = session['qr_token']?.toString() ?? '';
    final attendees = (session['attendees'] is List)
        ? List<Map<String, dynamic>>.from(
            (session['attendees'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map)),
          )
        : <Map<String, dynamic>>[];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.sageGreen.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.sageBorder, width: 1.4),
      ),
      child: Column(
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const StatusPill(label: 'Aktif'),
              Text(
                session['judul_sesi']?.toString() ?? 'Sesi Presensi QR',
                style:
                    AppTheme.cardTitle(size: 17, color: AppTheme.forestGreen),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Kotak QR Code Resmi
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
                if (qrToken.isNotEmpty)
                  QrImageView(
                    data: qrToken,
                    version: QrVersions.auto,
                    size: 220,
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
                  'Rotasi keamanan token otomatis dalam ${_rotatesInSeconds}d (Anti-Screenshot)',
                  style: AppTheme.caption(
                    size: 11.5,
                    color: AppTheme.inkMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Countdown & Metadata Waktu Server
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                Text(
                  'Sisa Masa Aktif Sesi (Waktu Server)',
                  style: AppTheme.caption(size: 12, color: AppTheme.inkMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatCountdown(_remainingSeconds),
                  style: AppTheme.heading(
                    size: 26,
                    color: AppTheme.forestGreen,
                    weight: FontWeight.w700,
                  ),
                ),
                const Divider(height: 18),
                _metaLine('Waktu Pembuatan', session['created_at']?.toString() ?? '-'),
                const SizedBox(height: 4),
                _metaLine(
                  'Waktu Kedaluwarsa',
                  _formatEpochToLocalTime(session['expires_at_epoch']),
                ),
                const SizedBox(height: 4),
                _metaLine(
                  'Perangkat Sudah Absen',
                  '${session['hadir_count'] ?? 0} dari ${session['total_perangkat_aktif'] ?? 0} perangkat aktif',
                ),
              ],
            ),
          ),

          if (attendees.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Baru saja memindai:',
                style: AppTheme.label(size: 12, color: AppTheme.forestGreen),
              ),
            ),
            const SizedBox(height: 6),
            ...attendees.take(4).map(
              (a) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 14, color: AppTheme.statusSuccess),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${a['full_name']} (${a['jabatan']})',
                        style: AppTheme.caption(
                            size: 12, color: AppTheme.inkPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      (a['waktu_absen']?.toString() ?? '').split(' ').last,
                      style:
                          AppTheme.caption(size: 11.5, color: AppTheme.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(),
                onPressed: () => _loadQrSession(),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Segarkan QR'),
              ),
              ElevatedButton.icon(
                style: AppTheme.primaryButtonStyle(
                  backgroundColor: AppTheme.statusDanger,
                ),
                onPressed: () =>
                    _handleEndSession((session['id'] as num).toInt()),
                icon: const Icon(Icons.stop_circle_outlined, size: 17),
                label: const Text('Akhiri Sesi Manual'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metaLine(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTheme.caption(size: 12)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: AppTheme.body(
              size: 12.5,
              color: AppTheme.inkPrimary,
              weight: FontWeight.w600,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildNoActiveQrPlaceholder() {
    return const EmptyStatePanel(
      icon: Icons.qr_code_scanner_rounded,
      title: 'Tidak Ada Sesi QR Absensi yang Aktif',
      subtitle:
          'Buat sesi absensi baru di panel samping/bawah untuk menampilkan QR Code resmi yang dapat dipindai seluruh perangkat desa.',
    );
  }

  Widget _buildCreateQrPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Buat Sesi QR Absensi Baru',
            style: AppTheme.cardTitle(size: 17, color: AppTheme.forestGreen),
          ),
          const SizedBox(height: 6),
          Text(
            'Masa aktif dihitung berdasarkan waktu server (8 hingga maksimal 12 jam). Membuka sesi baru otomatis mengakhiri sesi sebelumnya.',
            style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _selectedJenis,
            dropdownColor: AppTheme.white,
            decoration: AppTheme.inputDecoration(
              label: 'Periode Presensi',
              prefixIcon: Icons.schedule_rounded,
            ),
            items: const [
              DropdownMenuItem(
                value: 'MASUK',
                child: Text('Presensi Masuk Kerja (Batas Tepat 08:00)'),
              ),
              DropdownMenuItem(
                value: 'PULANG',
                child: Text('Presensi Pulang Kerja'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _selectedJenis = v);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _selectedDurationHours,
            dropdownColor: AppTheme.white,
            decoration: AppTheme.inputDecoration(
              label: 'Durasi Masa Aktif QR (8 – 12 Jam)',
              prefixIcon: Icons.timelapse_rounded,
            ),
            items: const [8, 9, 10, 11, 12]
                .map(
                  (jam) => DropdownMenuItem(
                    value: jam,
                    child: Text(
                      jam == 8 ? '8 Jam (Default Hari Kerja)' : '$jam Jam',
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedDurationHours = v);
            },
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: _isCreatingQr ? null : _handleCreateQrSession,
              icon: _isCreatingQr
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.white,
                      ),
                    )
                  : const Icon(Icons.qr_code_2_rounded, size: 19),
              label: Text(
                _activeSession != null && _activeSession!['is_active'] == true
                    ? 'Ganti & Buat Sesi QR Baru'
                    : 'Aktifkan & Tampilkan QR Code',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== VIEW 2: REKAP ABSENSI SELURUH PERANGKAT ====================
  Widget _buildRekapView(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useTable = width >= 880;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 8,
              children: [
                _modeChip('harian', 'Rekap Harian'),
                _modeChip('bulanan', 'Rekap Bulanan'),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  style: AppTheme.secondaryOutlineStyle(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                  ),
                  onPressed: _loadRekap,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Muat Ulang'),
                ),
                ElevatedButton.icon(
                  style: AppTheme.warmSandButtonStyle(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                  ),
                  onPressed: _handleExportCsv,
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Export CSV'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Filter Controls (Tanggal/Bulan, Pencarian Nama, Filter Jabatan, Filter Status)
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_rekapMode == 'harian')
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                ),
                onPressed: () async {
                  final initial =
                      DateTime.tryParse(_selectedDate) ?? DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: initial,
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
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text('Tanggal: $_selectedDate'),
              )
            else
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedMonth,
                  dropdownColor: AppTheme.white,
                  decoration: AppTheme.inputDecoration(label: 'Periode Bulan'),
                  items: List.generate(6, (idx) {
                    final d = DateTime(
                        DateTime.now().year, DateTime.now().month - idx, 1);
                    final ym =
                        '${d.year}-${d.month.toString().padLeft(2, '0')}';
                    return DropdownMenuItem(value: ym, child: Text(ym));
                  }),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _selectedMonth = v);
                      _loadRekap();
                    }
                  },
                ),
              ),
            SizedBox(
              width: 220,
              child: TextField(
                controller: _searchRekapCtrl,
                onSubmitted: (_) => _loadRekap(),
                decoration: AppTheme.inputDecoration(
                  label: 'Cari Nama / NIPD',
                  prefixIcon: Icons.search_rounded,
                ),
              ),
            ),
            SizedBox(
              width: 190,
              child: DropdownButtonFormField<String>(
                initialValue: _filterJabatan,
                dropdownColor: AppTheme.white,
                decoration: AppTheme.inputDecoration(label: 'Filter Jabatan'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Semua Jabatan')),
                  DropdownMenuItem(
                      value: 'Kepala Desa', child: Text('Kepala Desa')),
                  DropdownMenuItem(
                      value: 'Sekretaris', child: Text('Sekretaris Desa')),
                  DropdownMenuItem(value: 'Kaur', child: Text('Kaur')),
                  DropdownMenuItem(value: 'Kasi', child: Text('Kasi')),
                ],
                onChanged: (v) {
                  setState(() => _filterJabatan = v ?? '');
                  _loadRekap();
                },
              ),
            ),
            if (_rekapMode == 'harian')
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<String>(
                  initialValue: _filterStatus,
                  dropdownColor: AppTheme.white,
                  decoration: AppTheme.inputDecoration(label: 'Filter Status'),
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('Semua Status')),
                    ..._managedStatuses.map(
                      (s) => DropdownMenuItem(value: s, child: Text(s)),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _filterStatus = v ?? '');
                    _loadRekap();
                  },
                ),
              ),
          ],
        ),

        if (_rekapMode == 'harian' && _rekapSummary.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _summaryBadge(
                'Total Perangkat',
                '${_rekapSummary['total_perangkat'] ?? 0}',
                AppTheme.forestGreen,
              ),
              _summaryBadge(
                'Sudah Hadir',
                '${_rekapSummary['hadir'] ?? 0}',
                AppTheme.statusSuccess,
              ),
              _summaryBadge(
                'Terlambat',
                '${_rekapSummary['terlambat'] ?? 0}',
                AppTheme.statusWarning,
              ),
              _summaryBadge(
                'Izin / Cuti / Dinas',
                '${_rekapSummary['izin_cuti_dinas'] ?? 0}',
                AppTheme.statusInfo,
              ),
              _summaryBadge(
                'Belum Scan / Konfirmasi',
                '${_rekapSummary['belum_hadir'] ?? 0}',
                AppTheme.inkMuted,
              ),
            ],
          ),
        ],

        const SizedBox(height: 18),

        if (_isLoadingRekap)
          const LoadingStatePanel(label: 'Memuat rekapitulasi kehadiran...')
        else if (_rekapError != null)
          ApiErrorPanel(message: _rekapError!, onRetry: _loadRekap)
        else if (_rekapRows.isEmpty)
          const EmptyStatePanel(
            icon: Icons.assignment_ind_outlined,
            title: 'Data Rekap Tidak Ditemukan',
            subtitle: 'Tidak ada data perangkat desa yang cocok dengan filter.',
          )
        else if (_rekapMode == 'bulanan')
          _buildMonthlyRekapList(useTable)
        else if (useTable)
          _buildDailyDesktopTable()
        else
          _buildDailyMobileCards(),
      ],
    );
  }

  Widget _modeChip(String modeKey, String title) {
    final active = _rekapMode == modeKey;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () {
        setState(() => _rekapMode = modeKey);
        _loadRekap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppTheme.sageGreen : AppTheme.cream,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(
            color: active ? AppTheme.forestGreen : AppTheme.borderSubtle,
          ),
        ),
        child: Text(
          title,
          style: AppTheme.label(
            size: 12.5,
            color: active ? AppTheme.forestGreen : AppTheme.inkSecondary,
          ),
        ),
      ),
    );
  }

  Widget _summaryBadge(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            val,
            style: AppTheme.heading(
              size: 18,
              color: color,
              weight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: AppTheme.caption(size: 11.8, color: AppTheme.inkSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyDesktopTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 800),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AppTheme.cream),
          columns: [
            DataColumn(
                label: Text('Perangkat Desa', style: AppTheme.label())),
            DataColumn(label: Text('Jabatan', style: AppTheme.label())),
            DataColumn(label: Text('Waktu Absen', style: AppTheme.label())),
            DataColumn(label: Text('Status', style: AppTheme.label())),
            DataColumn(label: Text('Keterangan', style: AppTheme.label())),
            if (ApiService.isAdmin)
              DataColumn(label: Text('Kelola', style: AppTheme.label())),
          ],
          rows: _rekapRows.map((r) {
            final terlambat = (r['terlambat_menit'] as num?)?.toInt() ?? 0;
            return DataRow(
              cells: [
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r['full_name']?.toString() ?? '-',
                        style: AppTheme.cardTitle(size: 14),
                      ),
                      Text(
                        'NIPD: ${r['nipd'] ?? '-'}',
                        style: AppTheme.caption(size: 11.5),
                      ),
                    ],
                  ),
                ),
                DataCell(Text(r['jabatan']?.toString() ?? '-',
                    style: AppTheme.body(size: 13))),
                DataCell(
                  Text(
                    r['waktu_masuk'] != null
                        ? '${(r['waktu_masuk'] as String).split(' ').last} (${r['metode']})'
                        : '-',
                    style: AppTheme.body(size: 13),
                  ),
                ),
                DataCell(
                  StatusPill(
                    label: r['status_kehadiran']?.toString() ?? 'Belum Hadir',
                  ),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                      terlambat > 0
                          ? 'Terlambat $terlambat mnt ${r['keterangan'] ?? ''}'
                          : (r['keterangan']?.toString().isNotEmpty == true
                              ? r['keterangan'].toString()
                              : '-'),
                      style: AppTheme.caption(size: 12),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (ApiService.isAdmin)
                  DataCell(
                    TextButton.icon(
                      onPressed: () => _showManageStatusDialog(r),
                      icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                      label: const Text('Ubah Status'),
                    ),
                  ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildDailyMobileCards() {
    return Column(
      children: _rekapRows.map((r) {
        final terlambat = (r['terlambat_menit'] as num?)?.toInt() ?? 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppTheme.cream,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    r['full_name']?.toString() ?? '-',
                    style: AppTheme.cardTitle(size: 15),
                  ),
                  StatusPill(
                    label: r['status_kehadiran']?.toString() ?? 'Belum Hadir',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${r['jabatan'] ?? '-'} • NIPD: ${r['nipd'] ?? '-'}',
                style: AppTheme.caption(size: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'Waktu Absen: ${r['waktu_masuk'] ?? 'Belum melakukan scan'} ${r['metode'] != '-' ? '(${r['metode']})' : ''}',
                style: AppTheme.body(size: 12.8, color: AppTheme.inkPrimary),
              ),
              if (terlambat > 0 ||
                  (r['keterangan']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  terlambat > 0
                      ? 'Catatan: Terlambat $terlambat menit. ${r['keterangan'] ?? ''}'
                      : 'Catatan: ${r['keterangan']}',
                  style: AppTheme.caption(
                      size: 12, color: AppTheme.warmSandDark),
                ),
              ],
              if (ApiService.isAdmin) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _showManageStatusDialog(r),
                    icon: const Icon(Icons.edit_calendar_outlined, size: 15),
                    label: const Text('Atur Izin / Cuti / Status'),
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMonthlyRekapList(bool useTable) {
    if (useTable) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 780),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(AppTheme.cream),
            columns: [
              DataColumn(label: Text('Perangkat', style: AppTheme.label())),
              DataColumn(label: Text('Jabatan', style: AppTheme.label())),
              DataColumn(label: Text('Total Hadir', style: AppTheme.label())),
              DataColumn(label: Text('Tepat Waktu', style: AppTheme.label())),
              DataColumn(label: Text('Terlambat', style: AppTheme.label())),
              DataColumn(
                  label: Text('Izin / Sakit / Cuti / Dinas',
                      style: AppTheme.label())),
            ],
            rows: _rekapRows.map((r) {
              return DataRow(
                cells: [
                  DataCell(Text(r['full_name']?.toString() ?? '-',
                      style: AppTheme.cardTitle(size: 14))),
                  DataCell(Text(r['jabatan']?.toString() ?? '-',
                      style: AppTheme.body(size: 13))),
                  DataCell(Text('${r['total_hadir'] ?? 0} hari',
                      style: AppTheme.label())),
                  DataCell(Text('${r['tepat_waktu'] ?? 0}')),
                  DataCell(Text('${r['terlambat'] ?? 0}')),
                  DataCell(
                    Text(
                      'Izin: ${r['izin'] ?? 0} • Sakit: ${r['sakit'] ?? 0} • Cuti: ${r['cuti'] ?? 0} • Dinas: ${r['dinas_luar'] ?? 0}',
                      style: AppTheme.caption(size: 12),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      );
    }

    return Column(
      children: _rekapRows.map((r) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppTheme.cream,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r['full_name']?.toString() ?? '-',
                style: AppTheme.cardTitle(size: 15),
              ),
              Text(
                '${r['jabatan'] ?? '-'} • Periode ${r['bulan'] ?? _selectedMonth}',
                style: AppTheme.caption(size: 12),
              ),
              const Divider(height: 16),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Text('Hadir: ${r['total_hadir'] ?? 0} hr',
                      style: AppTheme.label(size: 12)),
                  Text('Terlambat: ${r['terlambat'] ?? 0}',
                      style: AppTheme.caption(size: 12)),
                  Text('Izin/Sakit: ${(r['izin'] ?? 0) + (r['sakit'] ?? 0)}',
                      style: AppTheme.caption(size: 12)),
                  Text('Cuti/Dinas: ${(r['cuti'] ?? 0) + (r['dinas_luar'] ?? 0)}',
                      style: AppTheme.caption(size: 12)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
