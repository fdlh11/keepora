import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum ProcessDialogOutcome {
  success,
  error,
}

class ProcessDialogResult {
  final ProcessDialogOutcome outcome;
  final String title;
  final String? subtitle;

  const ProcessDialogResult({
    required this.outcome,
    required this.title,
    this.subtitle,
  });
}

/// Menampilkan dialog animasi bertahap:
/// 1. Fase Loading (spinner + teks proses)
/// 2. Transisi mulus ke Fase Sukses (lingkaran hijau + centang tergambar)
///    atau Fase Gagal (lingkaran merah + ikon silang X + getaran halus)
Future<T?> showAnimatedProcessDialog<T>(
  BuildContext context, {
  required Future<ProcessDialogResult> Function() task,
  String loadingTitle = 'Memeriksa Data...',
  String? loadingSubtitle = 'Mohon tunggu sebentar',
  Duration minLoadingDuration = const Duration(milliseconds: 650),
  Duration resultDisplayDuration = const Duration(milliseconds: 1300),
}) async {
  if (!context.mounted) return null;

  final controller = _ProcessDialogController(
    loadingTitle: loadingTitle,
    loadingSubtitle: loadingSubtitle,
  );

  // Jalankan proses async berbarengan dengan durasi loading minimum
  unawaited(() async {
    final stopwatch = Stopwatch()..start();
    ProcessDialogResult outcomeResult;
    try {
      outcomeResult = await task();
    } catch (e) {
      outcomeResult = ProcessDialogResult(
        outcome: ProcessDialogOutcome.error,
        title: 'Terjadi Kesalahan',
        subtitle: e.toString(),
      );
    }

    final remaining = minLoadingDuration - stopwatch.elapsed;
    if (remaining > Duration.zero) {
      await Future.delayed(remaining);
    }

    controller.complete(outcomeResult);
  }());

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Proses',
    barrierColor: Colors.black.withValues(alpha: 0.48),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) {
      return _AnimatedProcessDialogContent(
        controller: controller,
        resultDisplayDuration: resultDisplayDuration,
      );
    },
    transitionBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );

  return null;
}

/// Helper lama tetap dipertahankan agar kompatibel jika dipanggil langsung
Future<void> showSuccessStateDialog(
  BuildContext context, {
  required String title,
  String? subtitle,
  Duration displayDuration = const Duration(milliseconds: 1250),
}) async {
  await showAnimatedProcessDialog(
    context,
    minLoadingDuration: Duration.zero,
    resultDisplayDuration: displayDuration,
    task: () async => ProcessDialogResult(
      outcome: ProcessDialogOutcome.success,
      title: title,
      subtitle: subtitle,
    ),
  );
}

class _ProcessDialogController extends ChangeNotifier {
  String title;
  String? subtitle;
  ProcessDialogOutcome? outcome;

  _ProcessDialogController({
    required String loadingTitle,
    String? loadingSubtitle,
  })  : title = loadingTitle,
        subtitle = loadingSubtitle;

  bool get isCompleted => outcome != null;

  void complete(ProcessDialogResult result) {
    outcome = result.outcome;
    title = result.title;
    subtitle = result.subtitle;
    notifyListeners();
  }
}

class _AnimatedProcessDialogContent extends StatefulWidget {
  final _ProcessDialogController controller;
  final Duration resultDisplayDuration;

  const _AnimatedProcessDialogContent({
    required this.controller,
    required this.resultDisplayDuration,
  });

  @override
  State<_AnimatedProcessDialogContent> createState() =>
      _AnimatedProcessDialogContentState();
}

class _AnimatedProcessDialogContentState
    extends State<_AnimatedProcessDialogContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _resultAnimController;
  late final Animation<double> _circlePopScale;
  late final Animation<double> _rippleScale;
  late final Animation<double> _rippleOpacity;
  late final Animation<double> _strokeProgress;
  late final Animation<double> _errorShake;
  Timer? _dismissTimer;
  bool _hasTriggeredResult = false;

  @override
  void initState() {
    super.initState();
    _resultAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );

    _circlePopScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.72, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _resultAnimController,
        curve: const Interval(0.0, 0.55),
      ),
    );

    _rippleScale = Tween<double>(begin: 0.85, end: 1.48).animate(
      CurvedAnimation(
        parent: _resultAnimController,
        curve: const Interval(0.15, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _rippleOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.30),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.30, end: 0.0),
        weight: 70,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _resultAnimController,
        curve: const Interval(0.15, 0.85),
      ),
    );

    _strokeProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _resultAnimController,
        curve: const Interval(0.28, 0.82, curve: Curves.easeOutCubic),
      ),
    );

    _errorShake = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _resultAnimController,
        curve: const Interval(0.20, 0.75, curve: Curves.easeOut),
      ),
    );

    widget.controller.addListener(_onStateChanged);
    if (widget.controller.isCompleted) {
      _onStateChanged();
    }
  }

  void _onStateChanged() {
    if (!mounted || _hasTriggeredResult) return;
    if (widget.controller.isCompleted) {
      _hasTriggeredResult = true;
      setState(() {});
      _resultAnimController.forward();

      _dismissTimer = Timer(widget.resultDisplayDuration, () {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onStateChanged);
    _dismissTimer?.cancel();
    _resultAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF004AAD);
    const successGreen = Color(0xFF16A34A);
    const errorRed = Color(0xFFDC2626);

    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E1E1E);
    final textSecondary =
        isDark ? Colors.grey.shade400 : const Color(0xFF6B7280);

    final outcome = widget.controller.outcome;
    final bool isLoading = outcome == null;
    final bool isSuccess = outcome == ProcessDialogOutcome.success;
    final Color activeColor = isLoading
        ? primaryBlue
        : (isSuccess ? successGreen : errorRed);

    return Center(
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: _resultAnimController,
          builder: (context, _) {
            final double shakeOffset = (!isLoading && !isSuccess)
                ? math.sin(_errorShake.value * math.pi * 4) *
                    7.0 *
                    (1.0 - _errorShake.value)
                : 0.0;

            return Transform.translate(
              offset: Offset(shakeOffset, 0),
              child: Container(
                width: 278,
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                decoration: BoxDecoration(
                  color: dialogBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark
                        ? Colors.grey.shade800
                        : const Color(0xFFE5E7EB),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                          Colors.black.withValues(alpha: isDark ? 0.48 : 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!isLoading)
                            Opacity(
                              opacity: _rippleOpacity.value,
                              child: Transform.scale(
                                scale: _rippleScale.value,
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: activeColor,
                                  ),
                                ),
                              ),
                            ),
                          Transform.scale(
                            scale: isLoading ? 1.0 : _circlePopScale.value,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isLoading
                                    ? activeColor.withValues(alpha: 0.12)
                                    : activeColor,
                                boxShadow: isLoading
                                    ? []
                                    : [
                                        BoxShadow(
                                          color: activeColor.withValues(
                                            alpha: 0.34,
                                          ),
                                          blurRadius: 14,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                              ),
                              child: isLoading
                                  ? Center(
                                      child: SizedBox(
                                        width: 30,
                                        height: 30,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3.2,
                                          color: isDark
                                              ? const Color(0xFF60A5FA)
                                              : primaryBlue,
                                        ),
                                      ),
                                    )
                                  : CustomPaint(
                                      painter: isSuccess
                                          ? _AnimatedCheckPainter(
                                              progress: _strokeProgress.value,
                                              color: Colors.white,
                                            )
                                          : _AnimatedCrossPainter(
                                              progress: _strokeProgress.value,
                                              color: Colors.white,
                                            ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: Column(
                        key: ValueKey('${widget.controller.outcome}_${widget.controller.title}'),
                        children: [
                          Text(
                            widget.controller.title,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.montserrat(
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          if (widget.controller.subtitle != null &&
                              widget.controller.subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              widget.controller.subtitle!,
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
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
      ..strokeWidth = 4.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p1 = Offset(size.width * 0.28, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.67);
    final p3 = Offset(size.width * 0.73, size.height * 0.36);

    final path = Path()..moveTo(p1.dx, p1.dy);

    if (progress <= 0.42) {
      final t = progress / 0.42;
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    } else {
      final t = (progress - 0.42) / 0.58;
      path.lineTo(p2.dx, p2.dy);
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

class _AnimatedCrossPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _AnimatedCrossPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 4.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final topLeft = Offset(size.width * 0.34, size.height * 0.34);
    final bottomRight = Offset(size.width * 0.66, size.height * 0.66);
    final topRight = Offset(size.width * 0.66, size.height * 0.34);
    final bottomLeft = Offset(size.width * 0.34, size.height * 0.66);

    // Garis pertama (\)
    final t1 = (progress / 0.5).clamp(0.0, 1.0);
    canvas.drawLine(
      topLeft,
      Offset(
        topLeft.dx + (bottomRight.dx - topLeft.dx) * t1,
        topLeft.dy + (bottomRight.dy - topLeft.dy) * t1,
      ),
      paint,
    );

    // Garis kedua (/)
    if (progress > 0.5) {
      final t2 = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
      canvas.drawLine(
        topRight,
        Offset(
          topRight.dx + (bottomLeft.dx - topRight.dx) * t2,
          topRight.dy + (bottomLeft.dy - topRight.dy) * t2,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedCrossPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}