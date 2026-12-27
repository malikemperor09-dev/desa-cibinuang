import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class PortalWargaScreen extends StatefulWidget {
  const PortalWargaScreen({super.key});

  @override
  State<PortalWargaScreen> createState() => _PortalWargaScreenState();
}

class _PortalWargaScreenState extends State<PortalWargaScreen> {
  final TextEditingController _kategoriController = TextEditingController();
  final TextEditingController _pesanController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

  List<Map<String, dynamic>> _suratList = [];
  List<Map<String, dynamic>> _pengaduanList = [];
  List<Map<String, dynamic>> _agendaList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadPortalData();
  }

  @override
  void dispose() {
    _kategoriController.dispose();
    _pesanController.dispose();
    super.dispose();
  }

  Future<void> _loadPortalData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        ApiService.fetchSurat(),
        ApiService.fetchPengaduan(),
        ApiService.fetchAgenda(),
      ]);
      if (!mounted) return;
      setState(() {
        _suratList = results[0];
        _pengaduanList = results[1];
        _agendaList = results[2];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Color _statusColorSurat(String status) {
    switch (status) {
      case 'Siap':
      case 'Selesai':
        return Colors.green;
      case 'Ditolak':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  Color _statusColorPengaduan(String status) {
    switch (status) {
      case 'Ditindaklanjuti':
        return Colors.blue;
      case 'Selesai':
        return Colors.green;
      case 'Ditolak':
        return Colors.red;
      default:
        return Colors.amber;
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _showFormPengaduanDialog(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
    });
    bool isSubmitting = false;
    String? formError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Colors.amber, width: 1),
              ),
              title: const Row(
                children: [
                  Icon(Icons.report_problem, color: Colors.amber),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Buat Pengaduan Warga',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kategori Pengaduan:',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _kategoriController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Contoh: Jalan Rusak, Kebersihan, Lampu Jalan',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Isi Laporan Pengaduan:',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _pesanController,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Tuliskan detail lokasi dan permasalahan secara jelas...',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.1),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Lampirkan Foto Bukti:',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white24,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          onPressed: () async {
                            await _pickImage(ImageSource.camera);
                            setStateDialog(() {});
                          },
                          icon: const Icon(Icons.camera_alt, size: 16),
                          label: const Text('Kamera', style: TextStyle(fontSize: 11)),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white24,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          onPressed: () async {
                            await _pickImage(ImageSource.gallery);
                            setStateDialog(() {});
                          },
                          icon: const Icon(Icons.photo_library, size: 16),
                          label: const Text('Galeri', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                    if (_selectedImageBytes != null) ...[
                      const SizedBox(height: 10),
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _selectedImageBytes!,
                              height: 100,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.black54,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.close, size: 14, color: Colors.white),
                                onPressed: () {
                                  setStateDialog(() {
                                    _selectedImage = null;
                                    _selectedImageBytes = null;
                                  });
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (formError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        formError!,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal', style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final kategori = _kategoriController.text.trim();
                          final pesan = _pesanController.text.trim();
                          if (kategori.isEmpty || pesan.isEmpty) {
                            setStateDialog(() {
                              formError = 'Kategori dan isi laporan wajib diisi.';
                            });
                            return;
                          }
                          setStateDialog(() {
                            isSubmitting = true;
                            formError = null;
                          });
                          try {
                            final created = await ApiService.submitPengaduan(
                              kategori: kategori,
                              pesan: pesan,
                              foto: _selectedImage,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _kategoriController.clear();
                            _pesanController.clear();
                            setState(() {
                              _selectedImage = null;
                              _selectedImageBytes = null;
                            });
                            final kode = created['kode_laporan']?.toString() ?? '-';
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Pengaduan berhasil dikirim! Kode laporan: $kode',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                            _loadPortalData();
                          } catch (e) {
                            setStateDialog(() {
                              isSubmitting = false;
                              formError = e.toString();
                            });
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : const Text(
                          'Kirim Laporan',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Portal Warga
              const Center(
                child: Column(
                  children: [
                    Text(
                      'PORTAL WARGA DIGITAL',
                      style: TextStyle(
                        color: Colors.amber,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Pusat layanan mandiri, pemantauan berkas, dan pengaduan warga Desa Cibinuang',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: CircularProgressIndicator(color: Colors.amber),
                  ),
                )
              else if (_errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.withOpacity(0.4)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: _loadPortalData,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else ...[
                // Bagian 1: Status Pengajuan Surat
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Status Pengajuan Surat:',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.amber),
                      tooltip: 'Muat ulang data',
                      onPressed: _loadPortalData,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_suratList.isEmpty)
                  const Text(
                    'Belum ada pengajuan surat.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  )
                else
                  ..._suratList.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildSuratCard(
                        kode: s['kode_surat']?.toString() ?? '-',
                        namaSurat: s['jenis_surat']?.toString() ?? '-',
                        tanggal: 'Tanggal Pengajuan: ${s['tanggal_label'] ?? s['created_at'] ?? '-'}',
                        status: s['status']?.toString() ?? 'Proses',
                        statusColor: _statusColorSurat(s['status']?.toString() ?? ''),
                      ),
                    ),
                  ),
                const SizedBox(height: 20),

                // Bagian 2: Layanan Pengaduan Warga & Tombol Buat Pengaduan
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Layanan Pengaduan Warga:',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => _showFormPengaduanDialog(context),
                      icon: const Icon(Icons.add_comment, size: 16),
                      label: const Text(
                        'Buat Pengaduan',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_pengaduanList.isEmpty)
                  const Text(
                    'Belum ada laporan pengaduan warga.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  )
                else
                  ..._pengaduanList.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildPengaduanCard(
                        kodeLaporan: p['kode_laporan']?.toString() ?? '-',
                        kategori: p['kategori']?.toString() ?? '-',
                        pesan: p['pesan']?.toString() ?? '',
                        tanggal: p['tanggal_label']?.toString() ?? p['created_at']?.toString() ?? '-',
                        status: p['status']?.toString() ?? 'Diproses',
                        statusColor: _statusColorPengaduan(p['status']?.toString() ?? ''),
                        fotoUrl: p['foto_url']?.toString(),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),

                // Bagian 3: Agenda Desa
                const Text(
                  'Agenda & Pengumuman Desa:',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                if (_agendaList.isEmpty)
                  const Text(
                    'Belum ada agenda desa.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  )
                else
                  ..._agendaList.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildAgendaGlassCard(
                        judul: a['judul']?.toString() ?? '-',
                        tanggal: a['waktu_label']?.toString() ?? '-',
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Helper Widget Kartu Surat
  Widget _buildSuratCard({
    required String kode,
    required String namaSurat,
    required String tanggal,
    required String status,
    required Color statusColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    kode,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  namaSurat,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  tanggal,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.85),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper Widget Kartu Pengaduan
  Widget _buildPengaduanCard({
    required String kodeLaporan,
    required String kategori,
    required String pesan,
    required String tanggal,
    required String status,
    required Color statusColor,
    String? fotoUrl,
  }) {
    final fullFotoUrl = ApiService.resolveImageUrl(fotoUrl);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (fullFotoUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                fullFotoUrl,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        kodeLaporan,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        kategori,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  pesan,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  'Dilaporkan pada: $tanggal',
                  style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.85),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper Widget Agenda Card
  Widget _buildAgendaGlassCard({
    required String judul,
    required String tanggal,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: const TextStyle(
              color: Colors.amberAccent,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tanggal,
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
