import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../utils/top_notif.dart';
import 'akun_screen.dart';
import 'home_screen.dart';
import 'jadwal_screen.dart';
import 'login_screen.dart';
import 'riwayat_screen.dart';

class NavbarScreen extends StatefulWidget {
  final int initialIndex;

  const NavbarScreen({super.key, this.initialIndex = 0});

  @override
  State<NavbarScreen> createState() => _NavbarScreenState();
}

class _NavbarScreenState extends State<NavbarScreen>
    with WidgetsBindingObserver {
  late int _currentIndex;

  final AuthService _authService = AuthService();
  StreamSubscription<User?>? _userChangesSubscription;
  bool _sessionCheckInFlight = false;
  bool _handlingExpiredSession = false;

  static const List<
    ({IconData icon, IconData activeIcon, String label})
  > _navItems = [
    (
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    (
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today_rounded,
      label: 'Jadwal',
    ),
    (
      icon: Icons.watch_later_outlined,
      activeIcon: Icons.watch_later,
      label: 'Riwayat',
    ),
    (
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Akun',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;

    // Validasi sesi aktif ke server Firebase: tangkap perubahan status login
    // dari SDK dan periksa ulang setiap aplikasi kembali aktif.
    WidgetsBinding.instance.addObserver(this);
    _userChangesSubscription =
        _authService.userChanges.listen(_onAuthUserChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkSession();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _userChangesSubscription?.cancel();
    super.dispose();
  }

  void _onAuthUserChanged(User? user) {
    if (user != null) return;
    // Logout yang disengaja dari layar Akun/Profil sudah menangani navigasinya
    // sendiri, jadi jangan tampilkan pesan "sesi berakhir" untuk kasus itu.
    if (AuthService.isSignOutRequested) return;
    _handleExpiredSession('Sesi Anda telah berakhir. Silakan login kembali.');
  }

  Future<void> _checkSession() async {
    if (_handlingExpiredSession || _sessionCheckInFlight) return;
    _sessionCheckInFlight = true;

    try {
      final result = await _authService.validateSession();
      if (!mounted) return;

      switch (result) {
        case SessionCheckResult.valid:
        case SessionCheckResult.failed:
          // Gagal karena jaringan bukan alasan untuk logout paksa.
          return;
        case SessionCheckResult.signedOut:
          await _handleExpiredSession(
            'Sesi Anda telah berakhir. Silakan login kembali.',
          );
        case SessionCheckResult.userNotFound:
        case SessionCheckResult.userDisabled:
        case SessionCheckResult.invalidToken:
          await _handleExpiredSession(
            'Akun Anda tidak ditemukan atau sudah tidak aktif. '
            'Silakan login kembali.',
          );
      }
    } finally {
      _sessionCheckInFlight = false;
    }
  }

  Future<void> _handleExpiredSession(String message) async {
    if (_handlingExpiredSession) return;
    _handlingExpiredSession = true;

    final navigator = Navigator.of(context, rootNavigator: true);

    try {
      await _authService.signOut();
    } catch (_) {
      // Tetap arahkan ke halaman login walau signOut gagal.
    }

    if (!mounted) return;

    showTopNotif(context, message, isError: true);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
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

    // route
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
      // Daftar Halaman Navigasi
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      // Daftar Navigasi Bawah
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
          child: Row(
            children: List.generate(_navItems.length, (index) {
              final item = _navItems[index];
              final bool isSelected = _currentIndex == index;

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _switchTab(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.92,
                                end: 1.0,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: Icon(
                          isSelected ? item.activeIcon : item.icon,
                          key: ValueKey<IconData>(
                            isSelected ? item.activeIcon : item.icon,
                          ),
                          size: 25,
                          color: isSelected ? activeColor : inactiveColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: GoogleFonts.montserrat(
                          fontSize: 11.5,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? activeColor : inactiveColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
