import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/otp_service.dart';
import '../utils/morph_loading_button.dart';
import '../utils/top_notif.dart';

class PasswordBaruScreen extends StatefulWidget {
  const PasswordBaruScreen({super.key});

  @override
  State<PasswordBaruScreen> createState() => _PasswordBaruScreenState();
}

class _PasswordBaruScreenState extends State<PasswordBaruScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final OtpService _otpService = OtpService();
  bool _obscureText = true;
  bool _isLoading = false;
  String _passwordText = '';

  String get _email =>
      (ModalRoute.of(context)?.settings.arguments as String?) ?? '';

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() {
      if (_passwordText != _passwordController.text) {
        setState(() => _passwordText = _passwordController.text);
      }
    });
  }

  bool _isValidPassword(String pass) {
    if (pass.length != 8) return false;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pass);
    final hasLower = RegExp(r'[a-z]').hasMatch(pass);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pass);
    return hasUpper && hasLower && hasDigit;
  }

  int _getPasswordStrength(String pass) {
    if (pass.isEmpty) return 0;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pass);
    final hasLower = RegExp(r'[a-z]').hasMatch(pass);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pass);

    if (pass.length < 8 || !(hasUpper && hasLower && hasDigit)) return 1;
    return 3;
  }

  String? _getPasswordMissingHint(String pass) {
    if (pass.isEmpty) return null;

    final missing = <String>[];
    if (pass.length < 8) {
      missing.add('tepat 8 karakter (${pass.length}/8)');
    }
    if (!RegExp(r'[A-Z]').hasMatch(pass)) {
      missing.add('minimal 1 huruf kapital');
    }
    if (!RegExp(r'[a-z]').hasMatch(pass)) {
      missing.add('huruf kecil');
    }
    if (!RegExp(r'[0-9]').hasMatch(pass)) {
      missing.add('minimal 1 angka');
    }

    if (missing.isEmpty) return null;

    if (missing.length == 1) {
      return 'Wajib ${missing.first}';
    }
    final last = missing.removeLast();
    return 'Wajib ${missing.join(', ')} & $last';
  }

  Widget _buildPasswordStrengthIndicator(String pass, bool isDark) {
    final strength = _getPasswordStrength(pass);
    final missingHint = _getPasswordMissingHint(pass);
    final Color activeColor;
    final String label;

    switch (strength) {
      case 1:
        activeColor =
            isDark ? const Color(0xFFFCA5A5) : Colors.red.shade600;
        label = 'Belum Memenuhi Syarat';
        break;
      case 2:
        activeColor =
            isDark ? const Color(0xFFFDE047) : Colors.amber.shade700;
        label = 'Sedang';
        break;
      case 3:
        activeColor =
            isDark ? const Color(0xFF86EFAC) : Colors.green.shade600;
        label = 'Memenuhi Syarat';
        break;
      default:
        activeColor = Colors.grey.shade400;
        label = '';
    }

    final trackColor = isDark ? Colors.white12 : Colors.grey.shade300;
    final hintTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: pass.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: List.generate(3, (index) {
                            final isFilled = index < strength;
                            return Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
                                height: 4,
                                margin:
                                    EdgeInsets.only(right: index < 2 ? 5 : 0),
                                decoration: BoxDecoration(
                                  color: isFilled ? activeColor : trackColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          label,
                          key: ValueKey(label),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: activeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (missingHint != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      missingHint,
                      style: TextStyle(
                        fontSize: 11,
                        color: hintTextColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Future<void> _handleSavePassword() async {
    final newPassword = _passwordController.text.trim();
    if (newPassword.isEmpty) {
      showTopNotif(
        context,
        'Password baru tidak boleh kosong.',
        isError: true,
      );
      return;
    }

    if (newPassword.length != 8) {
      showTopNotif(
        context,
        'Password baru harus tepat 8 karakter.',
        isError: true,
      );
      return;
    }

    if (!RegExp(r'[A-Z]').hasMatch(newPassword)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung minimal 1 huruf kapital.',
        isError: true,
      );
      return;
    }

    if (!RegExp(r'[a-z]').hasMatch(newPassword)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung huruf kecil.',
        isError: true,
      );
      return;
    }

    if (!RegExp(r'[0-9]').hasMatch(newPassword)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung minimal 1 angka.',
        isError: true,
      );
      return;
    }

    if (!_isValidPassword(newPassword)) {
      showTopNotif(
        context,
        'Password harus tepat 8 karakter dengan kombinasi huruf kapital, huruf kecil, dan angka.',
        isError: true,
      );
      return;
    }

    if (_email.isEmpty) {
      showTopNotif(
        context,
        'Sesi email tidak ditemukan. Silakan ulangi dari awal.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      await Future.wait([
        _otpService.updatePasswordWithOtp(_email, newPassword),
        Future.delayed(const Duration(milliseconds: 600)),
      ]);

      if (mounted) {
        showTopNotif(
          context,
          'Password baru berhasil disimpan! Silakan masuk.',
        );
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(
          context,
          e.toString().replaceAll('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF0056C6);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : Colors.white;
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary =
        isDark ? Colors.grey.shade400 : Colors.black54;
    final fieldFillColor =
        isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade200;
    final hintColor = isDark ? Colors.grey.shade500 : Colors.black38;
    final iconColor = isDark ? Colors.grey.shade400 : Colors.black45;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: false,
      // AppBar Password Baru
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 80,
                      color: textPrimary,
                    ),
                    const SizedBox(height: 16),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Masukkan Password Baru',
                        maxLines: 1,
                        style: GoogleFonts.montserrat(
                          fontSize: 20.5,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Buat password baru tepat 8 karakter dengan kombinasi huruf kapital, huruf kecil, dan angka.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              // Input Password Baru
              Text(
                'Password Baru',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscureText,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(8),
                ],
                onSubmitted: (_) => _handleSavePassword(),
                style: TextStyle(color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Masukkan Password Baru...',
                  hintStyle: TextStyle(
                    color: hintColor,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: fieldFillColor,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureText
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: iconColor,
                    ),
                    onPressed: () =>
                        setState(() => _obscureText = !_obscureText),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              _buildPasswordStrengthIndicator(_passwordText, isDark),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
          child: MorphLoadingButton(
            label: 'Simpan Password',
            isLoading: _isLoading,
            onPressed: _handleSavePassword,
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
          ),
        ),
      ),
    );
  }
}