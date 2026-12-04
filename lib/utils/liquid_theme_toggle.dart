import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LiquidThemeToggle extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;

  const LiquidThemeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 56,
    this.height = 31,
  });

  @override
  State<LiquidThemeToggle> createState() => _LiquidThemeToggleState();
}

class _LiquidThemeToggleState extends State<LiquidThemeToggle>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _positionAnim;
  late Animation<double> _stretchAnim;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: widget.value ? 1.0 : 0.0,
    );

    _positionAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    // Melar maksimal di tengah lintasan, lalu memantul kenyal saat sampai ujung
    _stretchAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutQuad)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 58,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant LiquidThemeToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      if (widget.value) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _triggerToggle([bool? targetValue]) {
    final nextValue = targetValue ?? !widget.value;
    if (nextValue != widget.value) {
      HapticFeedback.lightImpact();
      widget.onChanged(nextValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    const double padding = 3.0;
    final double baseThumbSize = widget.height - (padding * 2);
    final double maxStretchExtra = baseThumbSize * 0.58;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        _triggerToggle();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      onHorizontalDragStart: (_) => setState(() => _isPressed = true),
      onHorizontalDragEnd: (details) {
        setState(() => _isPressed = false);
        final velocity = details.primaryVelocity ?? 0;
        if (velocity > 60) {
          _triggerToggle(true);
        } else if (velocity < -60) {
          _triggerToggle(false);
        } else {
          _triggerToggle();
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _positionAnim.value;
          final double pressFactor = _isPressed ? 0.65 : 0.0;
          final double stretch =
              (_stretchAnim.value + pressFactor).clamp(0.0, 1.0);

          // Saat melar memanjang, tinggi sedikit menyusut agar volume terlihat seperti cairan
          final double currentThumbWidth =
              baseThumbSize + (maxStretchExtra * stretch);
          final double currentThumbHeight =
              baseThumbSize - (2.2 * stretch);
          final double verticalOffset =
              padding + ((baseThumbSize - currentThumbHeight) / 2);

          final double availableTrack =
              widget.width - (padding * 2) - currentThumbWidth;
          final double thumbLeft = padding + (availableTrack * t);

          final Color trackColor = Color.lerp(
            const Color(0xFFD1D5DB),
            const Color(0xFF004AAD),
            t,
          )!;

          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: thumbLeft,
                  top: verticalOffset,
                  child: Container(
                    width: currentThumbWidth,
                    height: currentThumbHeight,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(currentThumbHeight / 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}