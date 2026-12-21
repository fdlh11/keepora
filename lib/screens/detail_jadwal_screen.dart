import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/jadwal_service.dart';
import '../utils/top_notif.dart';
import '../utils/custom_app_dropdown.dart';

class DetailJadwalScreen extends StatefulWidget {
  final String scheduleId;
  final Map<String, dynamic> data;

  const DetailJadwalScreen({
    super.key,
    required this.scheduleId,
    required this.data,
  });

  @override
  State<DetailJadwalScreen> createState() => _DetailJadwalScreenState();
}

class _DetailJadwalScreenState extends State<DetailJadwalScreen>
    with SingleTickerProviderStateMixin {
  final JadwalService _jadwalService = JadwalService();
  late Map<String, dynamic> _currentData;
  bool _isProcessing = false;

  late final AnimationController _trashLidController;
  late final Animation<double> _trashLidAngleAnim;
  late final Animation<double> _trashLidLiftAnim;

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

  @override
  void initState() {
    super.initState();
    _currentData = Map<String, dynamic>.from(widget.data);

    _trashLidController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _trashLidAngleAnim = Tween<double>(
      begin: 0.0,
      end: 34 * (math.pi / 180),
    ).animate(
      CurvedAnimation(
        parent: _trashLidController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInOutCubic,
      ),
    );
    _trashLidLiftAnim = Tween<double>(begin: 0.0, end: -2.2).animate(
      CurvedAnimation(
        parent: _trashLidController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _trashLidController.dispose();
    super.dispose();
  }

  String _formatTanggal(DateTime date) {
    return '${date.day} ${_bulanSingkat[date.month]} ${date.year}';
  }

  String _formatJam(DateTime date) {
    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');
    return '$jam:$menit WIB';
  }

  String _formatRupiah(num value) {
    final digits = value.round().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return 'Rp ${buffer.toString()}';
  }

  Future<void> _bukaHalamanEdit() async {
    final updatedData = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditJadwalScreen(
          scheduleId: widget.scheduleId,
          data: _currentData,
          jadwalService: _jadwalService,
        ),
      ),
    );

    if (updatedData != null && mounted) {
      setState(() {
        _currentData = updatedData;
      });
    }
  }

  Widget _buildAnimatedTrashIcon() {
    return AnimatedBuilder(
      animation: _trashLidController,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(24, 24),
          painter: _AnimatedTrashPainter(
            color: Colors.red,
            lidAngle: _trashLidAngleAnim.value,
            lidLift: _trashLidLiftAnim.value,
          ),
        );
      },
    );
  }

  Future<void> _konfirmasiHapus() async {
    await _trashLidController.forward();
    if (!mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirm = await showDialog<bool>(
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
                'Hapus Jadwal',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Jadwal ini akan dihapus permanen. Apakah Anda yakin ingin melanjutkan?',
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
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF004AAD),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Ya, Hapus',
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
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
                          'Batal',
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

    if (confirm != true) {
      if (mounted) {
        _trashLidController.reverse();
      }
      return;
    }

    setState(() => _isProcessing = true);
    try {
      await _jadwalService.hapusJadwal(widget.scheduleId);
      if (mounted) {
        showTopNotif(context, 'Jadwal berhasil dihapus.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(context, 'Gagal menghapus jadwal: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _selesaikanJadwalLangsung() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final statusNotifier = ValueNotifier<bool>(false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    BuildContext? activeDialogContext;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        activeDialogContext = dialogCtx;
        return PopScope(
          canPop: false,
          child: _CompletionStatusDialog(
            statusNotifier: statusNotifier,
            isDark: isDark,
          ),
        );
      },
    );

    try {
      // Beri jeda minimal agar fase proses terlihat jelas sebelum transisi sukses
      await Future.wait([
        _jadwalService.tandaiSelesai(
          scheduleId: widget.scheduleId,
          scheduleData: _currentData,
        ),
        Future.delayed(const Duration(milliseconds: 650)),
      ]);

      if (!mounted) return;

      // Transisi dari fase proses ke animasi sukses
      statusNotifier.value = true;

      // Tunggu animasi centang selesai tampil
      await Future.delayed(const Duration(milliseconds: 1250));

      if (activeDialogContext != null && activeDialogContext!.mounted) {
        Navigator.of(activeDialogContext!).pop();
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (activeDialogContext != null && activeDialogContext!.mounted) {
        Navigator.of(activeDialogContext!).pop();
      }
      if (mounted) {
        showTopNotif(context, 'Gagal menyelesaikan jadwal: $e', isError: true);
      }
    } finally {
      statusNotifier.dispose();
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;

    final Timestamp? ts = _currentData['scheduledAt'] as Timestamp?;
    final DateTime scheduledAt = ts?.toDate() ?? DateTime.now();
    final String notes = (_currentData['notes'] ?? '').toString();
    final num estimatedCost = (_currentData['estimatedCost'] as num?) ?? 0;
    final List<String> maintenanceTypes =
        JadwalService.parseMaintenanceTypes(_currentData);

    return Scaffold(
      backgroundColor: bgColor,
      // AppBar Detail Jadwal
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: _isProcessing ? null : () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back, color: textPrimary),
        ),
        title: Text(
          'Detail Jadwal',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isProcessing ? null : _bukaHalamanEdit,
            icon: const Icon(Icons.edit_outlined, color: Colors.blueAccent),
            tooltip: 'Edit Jadwal',
          ),
          IconButton(
            onPressed: _isProcessing ? null : _konfirmasiHapus,
            icon: _buildAnimatedTrashIcon(),
            tooltip: 'Hapus Jadwal',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLabel('Nama Jadwal', isDark),
            const SizedBox(height: 6),
            _buildReadOnlyBox((_currentData['title'] ?? '-').toString(), isDark),
            const SizedBox(height: 16),
            _buildLabel('Nama Barang', isDark),
            const SizedBox(height: 6),
            _buildReadOnlyBox(
                (_currentData['assetName'] ?? '-').toString(), isDark),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Tanggal Jadwal', isDark),
                      const SizedBox(height: 6),
                      _buildReadOnlyBox(_formatTanggal(scheduledAt), isDark),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Jam Jadwal', isDark),
                      const SizedBox(height: 6),
                      _buildReadOnlyBox(_formatJam(scheduledAt), isDark),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildLabel('Jenis Perawatan', isDark),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.grey.shade800 : Colors.grey.shade400,
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: maintenanceTypes.map((jenis) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF172554)
                          : const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      jenis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: accentBlue,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            _buildLabel('Estimasi Biaya Perawatan', isDark),
            const SizedBox(height: 6),
            _buildReadOnlyBox(_formatRupiah(estimatedCost), isDark),
            const SizedBox(height: 16),
            _buildLabel('Catatan Tambahan (Opsional)', isDark),
            const SizedBox(height: 6),
            _buildReadOnlyBox(notes.isEmpty ? '' : notes, isDark,
                minHeight: 90),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          // Button Tandai Selesai
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isProcessing ? null : _selesaikanJadwalLangsung,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: primaryBlue.withValues(alpha: 0.6),
                disabledForegroundColor: Colors.white70,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: Text(
                'Tandai Selesai',
                style: GoogleFonts.montserrat(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text, bool isDark) {
    return Text(
      text,
      style: GoogleFonts.montserrat(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
      ),
    );
  }

  Widget _buildReadOnlyBox(String value, bool isDark, {double minHeight = 48}) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade400,
        ),
      ),
      child: Text(
        value,
        style: TextStyle(
          fontSize: 14,
          color: isDark ? Colors.white70 : Colors.grey.shade700,
        ),
      ),
    );
  }
}

class _CompletionStatusDialog extends StatefulWidget {
  final ValueListenable<bool> statusNotifier;
  final bool isDark;

  const _CompletionStatusDialog({
    required this.statusNotifier,
    required this.isDark,
  });

  @override
  State<_CompletionStatusDialog> createState() =>
      _CompletionStatusDialogState();
}

class _CompletionStatusDialogState extends State<_CompletionStatusDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _checkController;
  late final Animation<double> _circleScaleAnim;
  late final Animation<double> _checkProgressAnim;

  @override
  void initState() {
    super.initState();
    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _circleScaleAnim = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _checkController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );

    _checkProgressAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _checkController,
        curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    widget.statusNotifier.addListener(_onStatusChanged);
  }

  void _onStatusChanged() {
    if (widget.statusNotifier.value && mounted) {
      _checkController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    widget.statusNotifier.removeListener(_onStatusChanged);
    _checkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialogBg = widget.isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textPrimary = widget.isDark ? Colors.white : Colors.black87;
    final textSecondary =
        widget.isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    const primaryBlue = Color(0xFF004AAD);
    final accentBlue = widget.isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final successGreen =
        widget.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      backgroundColor: dialogBg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: ValueListenableBuilder<bool>(
          valueListenable: widget.statusNotifier,
          builder: (context, isCompleted, _) {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: isCompleted
                  ? Column(
                      key: const ValueKey('completed'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _checkController,
                          builder: (context, _) {
                            return Transform.scale(
                              scale: _circleScaleAnim.value,
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: successGreen.withValues(
                                    alpha: widget.isDark ? 0.16 : 0.12,
                                  ),
                                  border: Border.all(
                                    color: successGreen.withValues(alpha: 0.45),
                                    width: 1.5,
                                  ),
                                ),
                                child: CustomPaint(
                                  painter: _AnimatedCheckPainter(
                                    progress: _checkProgressAnim.value,
                                    color: successGreen,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Perawatan Selesai!',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Jadwal telah dipindahkan ke Riwayat Perawatan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('processing'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accentBlue.withValues(
                              alpha: widget.isDark ? 0.16 : 0.1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: 30,
                            height: 30,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: accentBlue,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Menyelesaikan Jadwal...',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Menyimpan ke Riwayat Perawatan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedCheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _AnimatedCheckPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p1 = Offset(size.width * 0.30, size.height * 0.52);
    final p2 = Offset(size.width * 0.45, size.height * 0.66);
    final p3 = Offset(size.width * 0.72, size.height * 0.36);

    final path = Path()..moveTo(p1.dx, p1.dy);

    if (progress <= 0.42) {
      final t = progress / 0.42;
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = (progress - 0.42) / 0.58;
      path.lineTo(
        p2.dx + (p3.dx - p2.dx) * t,
        p2.dy + (p3.dy - p2.dy) * t,
      );
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

class _AnimatedTrashPainter extends CustomPainter {
  final Color color;
  final double lidAngle;
  final double lidLift;

  const _AnimatedTrashPainter({
    required this.color,
    required this.lidAngle,
    required this.lidLift,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // 1. Badan tong sampah (statis)
    final bodyPath = Path()
      ..moveTo(w * 0.27, h * 0.36)
      ..lineTo(w * 0.31, h * 0.80)
      ..quadraticBezierTo(w * 0.32, h * 0.86, w * 0.38, h * 0.86)
      ..lineTo(w * 0.62, h * 0.86)
      ..quadraticBezierTo(w * 0.68, h * 0.86, w * 0.69, h * 0.80)
      ..lineTo(w * 0.73, h * 0.36);
    canvas.drawPath(bodyPath, paint);

    // Garis vertikal dalam tong sampah
    canvas.drawLine(
      Offset(w * 0.43, h * 0.47),
      Offset(w * 0.44, h * 0.74),
      paint,
    );
    canvas.drawLine(
      Offset(w * 0.57, h * 0.47),
      Offset(w * 0.56, h * 0.74),
      paint,
    );

    // 2. Tutup & gagang tong sampah (berengsel di sisi kanan agar mangap ke atas)
    canvas.save();
    final pivot = Offset(w * 0.79, h * 0.31 + lidLift);
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(lidAngle);
    canvas.translate(-pivot.dx, -pivot.dy);

    // Garis tutup utama
    canvas.drawLine(
      Offset(w * 0.21, h * 0.31 + lidLift),
      Offset(w * 0.79, h * 0.31 + lidLift),
      paint,
    );

    // Gagang atas tutup
    final handlePath = Path()
      ..moveTo(w * 0.41, h * 0.31 + lidLift)
      ..lineTo(w * 0.41, h * 0.22 + lidLift)
      ..quadraticBezierTo(
        w * 0.41,
        h * 0.18 + lidLift,
        w * 0.45,
        h * 0.18 + lidLift,
      )
      ..lineTo(w * 0.55, h * 0.18 + lidLift)
      ..quadraticBezierTo(
        w * 0.59,
        h * 0.18 + lidLift,
        w * 0.59,
        h * 0.22 + lidLift,
      )
      ..lineTo(w * 0.59, h * 0.31 + lidLift);
    canvas.drawPath(handlePath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnimatedTrashPainter oldDelegate) {
    return oldDelegate.lidAngle != lidAngle ||
        oldDelegate.lidLift != lidLift ||
        oldDelegate.color != color;
  }
}

class EditJadwalScreen extends StatefulWidget {
  final String scheduleId;
  final Map<String, dynamic> data;
  final JadwalService jadwalService;

  const EditJadwalScreen({
    super.key,
    required this.scheduleId,
    required this.data,
    required this.jadwalService,
  });

  @override
  State<EditJadwalScreen> createState() => _EditJadwalScreenState();
}

class _EditJadwalScreenState extends State<EditJadwalScreen> {
  late TextEditingController _namaJadwalController;
  late TextEditingController _estimasiBiayaController;
  late TextEditingController _catatanController;
  final LayerLink _jenisLayerLink = LayerLink();
  final GlobalKey _jenisFieldKey = GlobalKey();
  OverlayEntry? _jenisOverlayEntry;

  String? _selectedAssetId;
  String? _selectedAssetName;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late List<String> _selectedJenisList;
  bool _isSaving = false;
  bool _submitted = false;
  bool _isJenisDropdownOpen = false;

  String? _namaJadwalError;
  String? _assetError;
  String? _dateError;
  String? _jenisError;
  String? _biayaError;

  late String _initialTitle;
  late String _initialAssetId;
  late DateTime _initialDate;
  late TimeOfDay _initialTime;
  late List<String> _initialMaintenanceTypes;
  late String _initialCostDigits;
  late String _initialNotes;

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

  bool _validateForm() {
    final namaJadwal = _namaJadwalController.text.trim();
    final pickedDay = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final cleanDigits =
        _estimasiBiayaController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final int parsedCost = int.tryParse(cleanDigits) ?? 0;

    String? namaErr;
    if (namaJadwal.isEmpty) {
      namaErr = 'Nama jadwal wajib diisi';
    }

    String? assetErr;
    if ((_selectedAssetId ?? '').isEmpty) {
      assetErr = 'Nama barang wajib dipilih';
    }

    String? dateErr;
    if (pickedDay.isBefore(_minScheduleDate)) {
      dateErr = 'Minimal tanggal besok';
    }

    String? jenisErr;
    if (_selectedJenisList.isEmpty) {
      jenisErr = 'Jenis perawatan wajib dipilih minimal 1';
    }

    String? biayaErr;
    if (parsedCost > 0 && parsedCost < 1000) {
      biayaErr = 'Estimasi biaya minimal Rp 1.000 (atau Rp 0)';
    }

    setState(() {
      _namaJadwalError = namaErr;
      _assetError = assetErr;
      _dateError = dateErr;
      _jenisError = jenisErr;
      _biayaError = biayaErr;
    });

    return namaErr == null &&
        assetErr == null &&
        dateErr == null &&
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
    if (_isSaving) return;
    if (_isJenisDropdownOpen) {
      _closeJenisDropdown();
      return;
    }

    FocusScope.of(context).unfocus();

    final renderBox =
        _jenisFieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final fieldSize = renderBox.size;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final menuBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final menuBorder = isDark ? Colors.grey.shade700 : Colors.grey.shade300;
    final textPrimary = isDark ? Colors.white : Colors.black87;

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

  @override
  void initState() {
    super.initState();
    _initialTitle = (widget.data['title'] ?? '').toString();
    _namaJadwalController = TextEditingController(text: _initialTitle);

    final num existingCost = (widget.data['estimatedCost'] as num?) ?? 0;
    _initialCostDigits =
        existingCost > 0 ? existingCost.round().toString() : '';
    _estimasiBiayaController = TextEditingController(
      text: existingCost > 0 ? _formatRibuan(_initialCostDigits) : '',
    );

    _initialNotes = (widget.data['notes'] ?? '').toString();
    _catatanController = TextEditingController(text: _initialNotes);

    _initialAssetId = (widget.data['assetId'] ?? '').toString();
    _selectedAssetId = _initialAssetId;
    _selectedAssetName = (widget.data['assetName'] ?? '').toString();

    final Timestamp? ts = widget.data['scheduledAt'] as Timestamp?;
    final DateTime dt = ts?.toDate() ?? DateTime.now();
    _initialDate = DateTime(dt.year, dt.month, dt.day);
    _initialTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
    _selectedDate = _initialDate;
    _selectedTime = _initialTime;

    final parsedTypes = JadwalService.parseMaintenanceTypes(widget.data)
        .where((t) => _jenisPerawatanList.contains(t))
        .toList();
    _initialMaintenanceTypes =
        parsedTypes.isNotEmpty ? parsedTypes : [_jenisPerawatanList.first];
    _selectedJenisList = List<String>.from(_initialMaintenanceTypes);
  }

  bool get _hasUnsavedChanges {
    final currentCostDigits =
        _estimasiBiayaController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return _namaJadwalController.text.trim() != _initialTitle.trim() ||
        (_selectedAssetId ?? '') != _initialAssetId ||
        _selectedDate.year != _initialDate.year ||
        _selectedDate.month != _initialDate.month ||
        _selectedDate.day != _initialDate.day ||
        _selectedTime.hour != _initialTime.hour ||
        _selectedTime.minute != _initialTime.minute ||
        !listEquals(_selectedJenisList, _initialMaintenanceTypes) ||
        currentCostDigits != _initialCostDigits ||
        _catatanController.text.trim() != _initialNotes.trim();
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
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Perubahan Belum Disimpan',
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Anda memiliki perubahan yang belum disimpan. Apakah Anda yakin ingin keluar tanpa menyimpan?',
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
                            'Lanjutkan Edit',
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

  Future<void> _pilihTanggal() async {
    _closeJenisDropdown();
    final minDate = _minScheduleDate;
    final initial = _selectedDate.isBefore(minDate) ? minDate : _selectedDate;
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
      initialTime: _selectedTime,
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
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _simpanPerubahan() async {
    _closeJenisDropdown();
    setState(() => _submitted = true);
    if (!_validateForm()) return;

    final namaJadwal = _namaJadwalController.text.trim();
    final cleanDigits =
        _estimasiBiayaController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final int parsedCost = int.tryParse(cleanDigits) ?? 0;

    setState(() => _isSaving = true);
    try {
      final scheduledAt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final double estimatedCost = parsedCost.toDouble();
      final typesCopy = List<String>.from(_selectedJenisList);
      final formattedType = JadwalService.formatMaintenanceTypes(typesCopy);

      await widget.jadwalService.updateJadwal(
        scheduleId: widget.scheduleId,
        title: namaJadwal,
        assetId: _selectedAssetId!,
        assetName: _selectedAssetName ?? '',
        scheduledAt: scheduledAt,
        maintenanceTypes: typesCopy,
        estimatedCost: estimatedCost,
        notes: _catatanController.text,
      );

      if (mounted) {
        final updatedMap = {
          ...widget.data,
          'title': namaJadwal,
          'assetId': _selectedAssetId!,
          'assetName': _selectedAssetName ?? '',
          'scheduledAt': Timestamp.fromDate(scheduledAt),
          'maintenanceType': formattedType,
          'maintenanceTypes': typesCopy,
          'estimatedCost': estimatedCost,
          'notes': _catatanController.text,
        };
        showTopNotif(context, 'Detail jadwal berhasil diperbarui.');
        Navigator.pop(context, updatedMap);
      }
    } on DuplicateScheduleException catch (e) {
      if (mounted) {
        showTopNotif(context, e.message, isError: true);
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(context, 'Gagal memperbarui jadwal: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final fieldBgColor =
        isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);
    final borderColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade400;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPress();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        // AppBar Edit Jadwal
        appBar: AppBar(
          backgroundColor: bgColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            onPressed: _isSaving ? null : _handleBackPress,
            icon: Icon(Icons.arrow_back, color: textPrimary),
          ),
          title: Text(
            'Edit Detail Jadwal',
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
                _buildLabel('Nama Jadwal', isDark),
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
                    isDark,
                    hasError: _namaJadwalError != null,
                  ),
                ),
                _buildErrorText(_namaJadwalError),
                const SizedBox(height: 16),
                // Dropdown Nama Barang
                _buildLabel('Nama Barang', isDark),
                const SizedBox(height: 8),
                StreamBuilder(
                  stream: widget.jadwalService.streamDaftarBarang(),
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
                      hint: _selectedAssetName?.isNotEmpty == true
                          ? _selectedAssetName!
                          : (docs.isEmpty
                              ? 'Belum ada data barang'
                              : 'Pilih nama barang'),
                      enabled: !_isSaving && docs.isNotEmpty,
                      fillColor: fieldBgColor,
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
                          _buildLabel('Tanggal Jadwal', isDark),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pilihTanggal,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: fieldBgColor,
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
                                      _formatTanggal(_selectedDate),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textPrimary,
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
                          _buildLabel('Jam Jadwal', isDark),
                          const SizedBox(height: 8),
                          InkWell(
                            onTap: _pilihJam,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: fieldBgColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _formatJam(_selectedTime),
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textPrimary,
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Dropdown Jenis Perawatan
                _buildLabel('Jenis Perawatan', isDark),
                const SizedBox(height: 8),
                _buildJenisDropdownField(
                  isDark: isDark,
                  fillColor: fieldBgColor,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
                _buildErrorText(_jenisError),
                const SizedBox(height: 16),
                // Input Estimasi Biaya
                _buildLabel('Estimasi Biaya Perawatan', isDark),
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
                    isDark,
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
                _buildLabel('Catatan Tambahan (Opsional)', isDark),
                const SizedBox(height: 8),
                TextField(
                  controller: _catatanController,
                  maxLines: 3,
                  onTap: _closeJenisDropdown,
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration:
                      _inputDecoration('Masukkan catatan tambahan...', isDark),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _simpanPerubahan,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            'Perbarui',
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

  Widget _buildLabel(String text, bool isDark) {
    return Text(
      text,
      style: GoogleFonts.montserrat(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
      ),
    );
  }

  InputDecoration _inputDecoration(
    String hint,
    bool isDark, {
    bool hasError = false,
  }) {
    final defaultBorderColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade400;
    final activeBorderColor = hasError ? Colors.redAccent : defaultBorderColor;
    final activeWidth = hasError ? 1.3 : 1.0;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13.5),
      filled: true,
      fillColor: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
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