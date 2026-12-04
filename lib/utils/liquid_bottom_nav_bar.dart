import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class LiquidNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const LiquidNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class LiquidBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<LiquidNavItem> items;

  const LiquidBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  State<LiquidBottomNavBar> createState() => _LiquidBottomNavBarState();
}

class _LiquidBottomNavBarState extends State<LiquidBottomNavBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  double _fromIndex = 0;
  double _toIndex = 0;

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.currentIndex.toDouble();
    _toIndex = widget.currentIndex.toDouble();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack, // Efek pantulan lentur saat mendarat
    );
  }

  @override
  void didUpdateWidget(covariant LiquidBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      // Ambil posisi terkini jika user tap cepat saat animasi masih berjalan
      final currentPos =
          _fromIndex + (_toIndex - _fromIndex) * _animation.value;
      _fromIndex = currentPos;
      _toIndex = widget.currentIndex.toDouble();
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final barBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final borderColor =
        isDark ? Colors.grey.shade800 : const Color(0xFFE2E8F0);
    final inactiveColor =
        isDark ? Colors.grey.shade400 : const Color(0xFF6B7280);
    final indicatorColor = isDark
        ? const Color(0xFF1D4ED8).withValues(alpha: 0.35)
        : const Color(0xFFDBEAFE);
    final activeTextColor =
        isDark ? const Color(0xFF93C5FD) : primaryBlue;

    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      height: 68,
      decoration: BoxDecoration(
        color: barBg,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemCount = widget.items.length;
          final slotWidth = constraints.maxWidth / itemCount;

          return AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              final t = _animation.value;
              final rawT = _controller.value;

              // Posisi horizontal pusat pill
              final currentSlot = _fromIndex + (_toIndex - _fromIndex) * t;
              final distance = (_toIndex - _fromIndex).abs();

              // Kurva sinus (0 -> 1 -> 0) untuk efek melar di tengah perjalanan
              final stretchFactor =
                  math.sin(rawT.clamp(0.0, 1.0) * math.pi) *
                      (0.38 * distance.clamp(1.0, 2.5));

              final basePillWidth = slotWidth - 12;
              final pillWidth = basePillWidth * (1.0 + stretchFactor);
              // Sedikit pipih secara vertikal saat melar agar terasa seperti cairan/karet
              final pillHeight = 52.0 * (1.0 - (stretchFactor * 0.14));

              final centerX = (currentSlot + 0.5) * slotWidth;
              final leftPos = (centerX - pillWidth / 2)
                  .clamp(6.0, constraints.maxWidth - pillWidth - 6.0);

              return Stack(
                alignment: Alignment.center,
                children: [
                  // Indikator Liquid Pill yang melar
                  Positioned(
                    left: leftPos,
                    child: Container(
                      width: pillWidth,
                      height: pillHeight,
                      decoration: BoxDecoration(
                        color: indicatorColor,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.5)
                              : const Color(0xFF93C5FD),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),

                  // Row Ikon & Label Tab
                  Row(
                    children: List.generate(itemCount, (index) {
                      final item = widget.items[index];
                      final isSelected = widget.currentIndex == index;

                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onTap(index),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: isSelected ? 1.08 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  isSelected ? item.activeIcon : item.icon,
                                  size: 23,
                                  color: isSelected
                                      ? activeTextColor
                                      : inactiveColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.montserrat(
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? activeTextColor
                                      : inactiveColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}