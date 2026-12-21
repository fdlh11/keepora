import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/jadwal_service.dart';
import '../utils/custom_app_dropdown.dart';
import '../utils/success_state_dialog.dart';

class TambahJadwalScreen extends StatefulWidget {
  const TambahJadwalScreen({super.key});

  @override
  State<TambahJadwalScreen> createState() => _TambahJadwalScreenState();
}

class _TambahJadwalScreenState extends State<TambahJadwalScreen> {
  final JadwalService _jadwalService = JadwalService();
  final TextEditingController _namaJadwalController = TextEditingController();
  final TextEditingController _estimasiBiayaController =
      TextEditingController();
  final TextEditingController _catatanController = TextEditingController();
  final LayerLink _jenisLayerLink = LayerLink();
  final GlobalKey _jenisFieldKey = GlobalKey();
  OverlayEntry? _jenisOverlayEntry;

  String? _selectedAssetId;
  String? _selectedAssetName;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  final List<String> _selectedJenisList = [];
  bool _isLoading = false;
  bool _submitted = false;
  bool _isJenisDropdownOpen = false;

  String? _namaJadwalError;
  String? _assetError;
  String? _dateError;
  String? _timeError;
  String? _jenisError;
  String? _biayaError;

  final List<String> _jenisPerawatanList = const [
    'Perawatan',
    'Perbaikan',
    'Pembersihan',
    'Penggantian Komponen',
    'Pengecekan Rutin',
  ];

  static const List<String> _bulanSingkat = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  DateTime get _minScheduleDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  bool get _hasUnsavedChanges {
    return _namaJadwalController.text.trim().isNotEmpty ||
        _selectedAssetId != null ||
        _selectedDate != null ||
        _selectedTime != null ||
        _selectedJenisList.isNotEmpty ||
        _estimasiBiayaController.text.trim().isNotEmpty ||
        _catatanController.text.trim().isNotEmpty;
  }

  bool _validateForm() {
    final namaJadwal = _namaJadwalController.text.trim();
    final cleanDigits =
        _estimasiBiayaController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final int parsedCost = int.tryParse(cleanDigits) ?? 0;

    String? namaErr;
    if (namaJadwal.isEmpty) {
      namaErr = 'Nama jadwal wajib diisi';
    }

    String? assetErr;
    if (_selectedAssetId == null || _selectedAssetId!.isEmpty) {
      assetErr = 'Nama barang wajib dipilih';
    }

    String? dateErr;
    if (_selectedDate == null) {
      dateErr = 'Tanggal wajib dipilih';
    } else {
      final pickedDay = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
      );
      if (pickedDay.isBefore(_minScheduleDate)) {
        dateErr = 'Minimal tanggal besok';
      }
    }

    String? timeErr;
    if (_selectedTime == null) {
      timeErr = 'Jam wajib dipilih';
    }

    String? jenisErr;
    if (_selectedJenisList.isEmpty) {
      jenisErr = 'Jenis perawatan wajib dipilih minimal 1';
    }

    String? biayaErr;
    if (cleanDigits.isEmpty) {
      biayaErr = 'Estimasi biaya wajib diisi';
    } else if (parsedCost > 0 && parsedCost < 1000) {
      biayaErr = 'Estimasi biaya minimal Rp 1.000 (atau Rp 0)';
    }

    setState(() {
      _namaJadwalError = namaErr;
      _assetError = assetErr;
      _dateError = dateErr;
      _timeError = timeErr;
      _jenisError = jenisErr;
      _biayaError = biayaErr;
    });

    return namaErr == null &&
        assetErr == null &&
        dateErr == null &&
        timeErr == null &&
        jenisErr == null &&
        biayaErr == null;
  }

  void _closeJenisDropdown() {
    _jenisOverlayEntry?.remove();
    _jenisOverlayEntry = null;
    if (mounted && _isJenisDropdownOpen) {
      setState(() => _isJenisDropdownOpen = false);
    }
  }

  void _toggleJenisDropdown() {
    if (_isLoading) return;
    if (_isJenisDropdownOpen) {
      _closeJenisDropdown();
      return;
    }

    FocusScope.of(context).unfocus();

    final renderBox =
        _jenisFieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final fieldSize = renderBox.size;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final menuBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final menuBorder = isDark ? Colors.grey.shade700 : Colors.grey.shade300;
    final textPrimary = theme.colorScheme.onSurface;

    _jenisOverlayEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeJenisDropdown,
              ),
            ),
            CompositedTransformFollower(
              link: _jenisLayerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              followerAnchor: Alignment.topLeft,
              offset: const Offset(0, 6),
              child: Material(
                color: Colors.transparent,
                child: StatefulBuilder(
                  builder: (context, setOverlayState) {
                    return Container(
                      width: fieldSize.width,
                      decoration: BoxDecoration(
                        color: menuBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: menuBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.45 : 0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children:
                              List.generate(_jenisPerawatanList.length, (idx) {
                            final jenis = _jenisPerawatanList[idx];
                            final isSelected =
                                _selectedJenisList.contains(jenis);

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (isSelected) {
                                        _selectedJenisList.remove(jenis);
                                      } else {
                                        _selectedJenisList.add(jenis);
                                      }
                                      if (_submitted) {
                                        _jenisError = _selectedJenisList.isEmpty
                                            ? 'Jenis perawatan wajib dipilih minimal 1'
                                            : null;
                                      }
                                    });
                                    setOverlayState(() {});
                                  },
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    color: isSelected
                                        ? (isDark
                                            ? const Color(0xFF172554)
                                                .withValues(alpha: 0.55)
                                            : const Color(0xFFEFF6FF))
                                        : Colors.transparent,
                                    child: Row(
                                      children: [
                                        Icon(
                                          isSelected
                                              ? Icons.check_box_rounded
                                              : Icons
                                                  .check_box_outline_blank_rounded,
                                          size: 20,
                                          color: isSelected
                                              ? accentBlue
                                              : Colors.grey.shade500,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            jenis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: isSelected
                                                  ? accentBlue
                                                  : textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (idx < _jenisPerawatanList.length - 1)
                                  Divider(
                                    height: 1,
                                    thickness: 0.6,
                                    color: menuBorder.withValues(alpha: 0.6),
                                  ),
                              ],
                            );
                          }),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_jenisOverlayEntry!);
    setState(() => _isJenisDropdownOpen = true);
  }

  Widget _buildErrorText(String? errorText) {
    if (errorText == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(
        errorText,
        style: const TextStyle(
          color: Colors.redAccent,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Future<void> _handleBackPress() async {
    _closeJenisDropdown();
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool? shouldLeave = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Perubahan Belum Disimpan',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Anda sedang mengisi jadwal baru. Data yang sudah diisi akan hilang jika Anda keluar.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF004AAD),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Lanjutkan Mengisi',
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF004AAD),
                          side: const BorderSide(
                            color: Color(0xFF64A1F4),
                            width: 1.2,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Keluar',
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (shouldLeave == true && mounted) {
      Navigator.pop(context);
    }
  }

  String _formatTanggal(DateTime date) {
    return '${date.day} ${_bulanSingkat[date.month]} ${date.year}';
  }

  String _formatJam(TimeOfDay time) {
    final jam = time.hour.toString().padLeft(2, '0');
    final menit = time.minute.toString().padLeft(2, '0');
    return '$jam:$menit WIB';
  }

  String _formatRibuan(String digits) {
    if (digits.isEmpty) return '';
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  void _onBiayaChanged(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = _formatRibuan(digits);
    if (formatted != value) {
      _estimasiBiayaController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    if (_submitted) _validateForm();
  }

  Future<void> _pilihTanggal() async {
    _closeJenisDropdown();
    final minDate = _minScheduleDate;
    final initial = (_selectedDate != null && !_selectedDate!.isBefore(minDate))
        ? _selectedDate!
        : minDate;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: isDark
                ? const ColorScheme.dark(
                    primary: Color(0xFF004AAD),
                    onPrimary: Colors.white,
                  )
                : const ColorScheme.light(primary: Color(0xFF004AAD)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        if (_submitted) _validateForm();
      });
    }
  }

  Future<void> _pilihJam() async {
    _closeJenisDropdown();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: isDark
                  ? const ColorScheme.dark(
                      primary: Color(0xFF004AAD),
                      onPrimary: Colors.white,
                    )
                  : const ColorScheme.light(primary: Color(0xFF004AAD)),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        if (_submitted) _timeError = null;
      });
    }
  }

  Future<void> _simpanJadwal() async {
    FocusScope.of(context).unfocus();
    _closeJenisDropdown();
    setState(() => _submitted = true);
    if (!_validateForm()) return;

    final namaJadwal = _namaJadwalController.text.trim();
    final cleanDigits =
        _estimasiBiayaController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final int parsedCost = int.tryParse(cleanDigits) ?? 0;

    setState(() => _isLoading = true);
    bool isSuccess = false;

    await showAnimatedProcessDialog(
      context,
      loadingTitle: 'Menyimpan Jadwal...',
      loadingSubtitle: 'Memeriksa bentrok jadwal perawatan',
      task: () async {
        try {
          final scheduledAt = DateTime(
            _selectedDate!.year,
            _selectedDate!.month,
            _selectedDate!.day,
            _selectedTime!.hour,
            _selectedTime!.minute,
          );

          final double estimatedCost = parsedCost.toDouble();

          await _jadwalService.tambahJadwal(
            title: namaJadwal,
            assetId: _selectedAssetId!,
            assetName: _selectedAssetName ?? '',
            scheduledAt: scheduledAt,
            maintenanceTypes: List<String>.from(_selectedJenisList),
            estimatedCost: estimatedCost,
            notes: _catatanController.text,
          );

          isSuccess = true;
          return ProcessDialogResult(
            outcome: ProcessDialogOutcome.success,
            title: 'Jadwal Berhasil Dibuat!',
            subtitle: '$namaJadwal untuk ${_selectedAssetName ?? 'barang'}',
          );
        } on DuplicateScheduleException catch (e) {
          return ProcessDialogResult(
            outcome: ProcessDialogOutcome.error,
            title: 'Jadwal Bentrok / Sudah Ada!',
            subtitle: e.message,
          );
        } catch (e) {
          return ProcessDialogResult(
            outcome: ProcessDialogOutcome.error,
            title: 'Gagal Menyimpan Jadwal',
            subtitle: e.toString().replaceFirst('Exception: ', ''),
          );
        }
      },
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (isSuccess) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _closeJenisDropdown();
    _namaJadwalController.dispose();
    _estimasiBiayaController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Widget _buildJenisDropdownField({
    required bool isDark,
    required Color fillColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    const primaryBlue = Color(0xFF004AAD);
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final hasError = _jenisError != null;

    final activeBorder = hasError
        ? Colors.redAccent
        : (_isJenisDropdownOpen ? primaryBlue : borderColor);
    final activeWidth = (hasError || _isJenisDropdownOpen) ? 1.4 : 1.0;

    return CompositedTransformTarget(
      link: _jenisLayerLink,
      child: GestureDetector(
        key: _jenisFieldKey,
        behavior: HitTestBehavior.opaque,
        onTap: _toggleJenisDropdown,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: activeBorder,
              width: activeWidth,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _selectedJenisList.isEmpty
                    ? Text(
                        'Pilih jenis perawatan',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.grey.shade500,
                        ),
                      )
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _selectedJenisList.map((jenis) {
                          return Container(
                            padding: const EdgeInsets.only(
                              left: 10,
                              top: 2,
                              bottom: 2,
                              right: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF172554)
                                  : const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  jenis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: accentBlue,
                                  ),
                                ),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    setState(() {
                                      _selectedJenisList.remove(jenis);
                                      if (_submitted) {
                                        _jenisError = _selectedJenisList.isEmpty
                                            ? 'Jenis perawatan wajib dipilih minimal 1'
                                            : null;
                                      }
                                    });
                                    _jenisOverlayEntry?.markNeedsBuild();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                      color: accentBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: _isJenisDropdownOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 22,
                  color: textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);

    final bgColor = theme.scaffoldBackgroundColor;
    final fieldFillColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPress();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        // AppBar Tambah Jadwal
        appBar: AppBar(
          backgroundColor: bgColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: textPrimary),
            onPressed: _isLoading ? null : _handleBackPress,
          ),
          title: Text(
            'Tambah Jadwal Baru',
            style: GoogleFonts.montserrat(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Input Nama Jadwal
                _buildLabel('Nama Jadwal', textPrimary),
                const SizedBox(height: 8),
                TextField(
                  controller: _namaJadwalController,
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  onTap: _closeJenisDropdown,
                  onChanged: (_) {
                    if (_submitted) _validateForm();
                  },
                  decoration: _inputDecoration(
                    'Masukkan nama jadwal...',
                    fillColor: fieldFillColor,
                    borderColor: borderColor,
                    hasError: _namaJadwalError != null,
                  ),
                ),
                _buildErrorText(_namaJadwalError),

                const SizedBox(height: 16),

                // Dropdown Nama Barang
                _buildLabel('Nama Barang', textPrimary),
                const SizedBox(height: 8),
                StreamBuilder(
                  stream: _jadwalService.streamDaftarBarang(),
                  builder: (context, snapshot) {
                    final docs = snapshot.data?.docs ?? [];
                    final assetNames = docs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>?;
                      return (data?['name'] ?? 'Tanpa Nama').toString();
                    }).toList();

                    String? activeName;
                    if (_selectedAssetId != null &&
                        docs.any((d) => d.id == _selectedAssetId)) {
                      final selectedDoc =
                          docs.firstWhere((d) => d.id == _selectedAssetId);
                      final selectedData =
                          selectedDoc.data() as Map<String, dynamic>?;
                      activeName = (selectedData?['name'] ?? '').toString();
                    }

                    return CustomAppDropdown(
                      value: activeName,
                      items: assetNames,
                      hint: docs.isEmpty
                          ? 'Belum ada data barang'
                          : 'Pilih nama barang',
                      enabled: !_isLoading && docs.isNotEmpty,
                      fillColor: fieldFillColor,
                      borderColor:
                          _assetError != null ? Colors.redAccent : borderColor,
                      textStyle: TextStyle(fontSize: 14, color: textPrimary),
                      onChanged: (selectedName) {
                        final idx = assetNames.indexOf(selectedName);
                        if (idx != -1) {
                          setState(() {
                            _selectedAssetId = docs[idx].id;
                            _selectedAssetName = selectedName;
                            if (_submitted) _assetError = null;
                          });
                        }
                      },
                    );
                  },
                ),
                _buildErrorText(_assetError),

                const SizedBox(height: 16),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Input Tanggal Jadwal
                          _buildLabel('Tanggal Jadwal', textPrimary),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pilihTanggal,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: fieldFillColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _dateError != null
                                      ? Colors.redAccent
                                      : borderColor,
                                  width: _dateError != null ? 1.3 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _selectedDate != null
                                          ? _formatTanggal(_selectedDate!)
                                          : 'Pilih Tanggal Jadwal',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: _selectedDate != null
                                            ? textPrimary
                                            : Colors.grey.shade500,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 18,
                                    color: textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _buildErrorText(_dateError),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Input Jam Jadwal
                          _buildLabel('Jam Jadwal', textPrimary),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pilihJam,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: fieldFillColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _timeError != null
                                      ? Colors.redAccent
                                      : borderColor,
                                  width: _timeError != null ? 1.3 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _selectedTime != null
                                          ? _formatJam(_selectedTime!)
                                          : 'Pilih Jam',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: _selectedTime != null
                                            ? textPrimary
                                            : Colors.grey.shade500,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.access_time_rounded,
                                    size: 18,
                                    color: textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _buildErrorText(_timeError),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Dropdown Jenis Perawatan
                _buildLabel('Jenis Perawatan', textPrimary),
                const SizedBox(height: 8),
                _buildJenisDropdownField(
                  isDark: isDark,
                  fillColor: fieldFillColor,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
                _buildErrorText(_jenisError),

                const SizedBox(height: 16),

                // Input Estimasi Biaya
                _buildLabel('Estimasi Biaya Perawatan', textPrimary),
                const SizedBox(height: 8),
                TextField(
                  controller: _estimasiBiayaController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onTap: _closeJenisDropdown,
                  onChanged: _onBiayaChanged,
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _inputDecoration(
                    '0',
                    fillColor: fieldFillColor,
                    borderColor: borderColor,
                    hasError: _biayaError != null,
                  ).copyWith(
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 14, right: 4),
                      child: Text(
                        'Rp',
                        style: TextStyle(
                          fontSize: 14,
                          color: textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 0,
                      minHeight: 0,
                    ),
                  ),
                ),
                _buildErrorText(_biayaError),

                const SizedBox(height: 16),

                // Input Catatan Tambahan
                _buildLabel('Catatan Tambahan (Opsional)', textPrimary),
                const SizedBox(height: 8),
                TextField(
                  controller: _catatanController,
                  maxLines: 3,
                  onTap: _closeJenisDropdown,
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _inputDecoration(
                    'Masukkan Catatan Tambahan (opsional)...',
                    fillColor: fieldFillColor,
                    borderColor: borderColor,
                  ),
                ),

                const SizedBox(height: 32),

                // Button Simpan Jadwal
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _simpanJadwal,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          primaryBlue.withValues(alpha: 0.72),
                      disabledForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.4,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Menyimpan...',
                                style: GoogleFonts.montserrat(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            'Tambah Jadwal',
                            style: GoogleFonts.montserrat(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text, Color color) {
    return Text(
      text,
      style: GoogleFonts.montserrat(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: color,
      ),
    );
  }

  InputDecoration _inputDecoration(
    String hint, {
    required Color fillColor,
    required Color borderColor,
    bool hasError = false,
  }) {
    final activeBorderColor = hasError ? Colors.redAccent : borderColor;
    final activeWidth = hasError ? 1.3 : 1.0;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13.5),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: activeBorderColor, width: activeWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: hasError ? Colors.redAccent : const Color(0xFF004AAD),
          width: 1.5,
        ),
      ),
    );
  }
}