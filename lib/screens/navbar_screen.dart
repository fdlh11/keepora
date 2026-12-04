import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'akun_screen.dart';
import 'home_screen.dart';
import 'jadwal_screen.dart';
import 'riwayat_screen.dart';

class NavbarScreen extends StatefulWidget {
  final int initialIndex;

  const NavbarScreen({super.key, this.initialIndex = 0});

  @override
  State<NavbarScreen> createState() => _NavbarScreenState();
}

class _NavbarScreenState extends State<NavbarScreen>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late AnimationController _liquidController;
  late Animation<double> _liquidAnimation;

  double _fromIndex = 0;
  double _toIndex = 0;

  static const List<({IconData icon, String label})> _navItems = [
    (icon: Icons.home_outlined, label: 'Beranda'),
    (icon: Icons.calendar_today_outlined, label: 'Jadwal'),
    (icon: Icons.access_time_rounded, label: 'Riwayat'),
    (icon: Icons.person_outline_rounded, label: 'Akun'),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _fromIndex = _currentIndex.toDouble();
    _toIndex = _currentIndex.toDouble();

    _liquidController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _liquidAnimation = CurvedAnimation(
      parent: _liquidController,
      curve: Curves.easeOutBack,
    );
  }

  @override
  void dispose() {
    _liquidController.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_currentIndex == index) return;

    final currentPos =
        _fromIndex + (_toIndex - _fromIndex) * _liquidAnimation.value;

    setState(() {
      _fromIndex = currentPos;
      _toIndex = index.toDouble();
      _currentIndex = index;
    });

    _liquidController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final navBgColor =
        isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF8FAFC);
    final navBorderColor =
        isDark ? Colors.grey.shade800 : const Color(0xFFC7D2FE);

    final activeColor =
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF004AAD);
    final inactiveColor =
        isDark ? Colors.grey.shade400 : const Color(0xFF737373);
    final liquidPillBg = isDark
        ? const Color(0xFF1D4ED8).withValues(alpha: 0.30)
        : const Color(0xFFDBEAFE);
    final liquidPillBorder = isDark
        ? const Color(0xFF60A5FA).withValues(alpha: 0.45)
        : const Color(0xFF93C5FD);

    final List<Widget> pages = [
      HomeScreen(
        onNavigateToJadwal: () => _switchTab(1),
      ),
      const JadwalScreen(),
      const RiwayatScreen(),
      const AkunScreen(),
    ];

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: false,
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: navBgColor,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(
              color: navBorderColor,
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final int itemCount = _navItems.length;
              final double slotWidth = constraints.maxWidth / itemCount;

              return AnimatedBuilder(
                animation: _liquidAnimation,
                builder: (context, _) {
                  final double t = _liquidAnimation.value;
                  final double rawT = _liquidController.value;

                  final double currentSlot =
                      _fromIndex + (_toIndex - _fromIndex) * t;
                  final double distance = (_toIndex - _fromIndex).abs();

                  // Efek melar horizontal & menyusut tipis secara vertikal di tengah transisi
                  final double stretchFactor =
                      math.sin(rawT.clamp(0.0, 1.0) * math.pi) *
                          (0.36 * distance.clamp(1.0, 2.5));

                  final double basePillWidth = slotWidth - 12;
                  final double pillWidth = basePillWidth * (1.0 + stretchFactor);
                  final double pillHeight =
                      52.0 * (1.0 - (stretchFactor * 0.14));

                  final double centerX = (currentSlot + 0.5) * slotWidth;
                  final double leftPos = (centerX - pillWidth / 2)
                      .clamp(6.0, constraints.maxWidth - pillWidth - 6.0);

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Kapsul Liquid Lentur di Belakang Tab Aktif
                      Positioned(
                        left: leftPos,
                        child: Container(
                          width: pillWidth,
                          height: pillHeight,
                          decoration: BoxDecoration(
                            color: liquidPillBg,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: liquidPillBorder,
                              width: 1.1,
                            ),
                          ),
                        ),
                      ),

                      // Deretan Item Navbar
                      Row(
                        children: List.generate(itemCount, (index) {
                          final item = _navItems[index];
                          final bool isSelected = _currentIndex == index;

                          return Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _switchTab(index),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AnimatedScale(
                                    scale: isSelected ? 1.08 : 1.0,
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutBack,
                                    child: Icon(
                                      item.icon,
                                      size: 25,
                                      color: isSelected
                                          ? activeColor
                                          : inactiveColor,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    item.label,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 11.5,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? activeColor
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
        ),
      ),
    );
  }
}