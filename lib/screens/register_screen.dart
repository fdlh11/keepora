import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../utils/morph_loading_button.dart';
import '../utils/top_notif.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with WidgetsBindingObserver {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmPasswordFocus = FocusNode();
  final AuthService _authService = AuthService();

  Timer? _emailDebounce;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _showEmailError = false;
  String _passwordText = '';
  String _confirmPasswordText = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _emailFocus.addListener(() {
      _scrollToFocused(animate: true);
      if (!_emailFocus.hasFocus) {
        _emailDebounce?.cancel();
        _validateEmailNow();
      }
    });
    _passwordFocus.addListener(() => _scrollToFocused(animate: true));
    _confirmPasswordFocus.addListener(() => _scrollToFocused(animate: true));

    _passwordController.addListener(() {
      if (_passwordText != _passwordController.text) {
        setState(() => _passwordText = _passwordController.text);
      }
    });
    _confirmPasswordController.addListener(() {
      if (_confirmPasswordText != _confirmPasswordController.text) {
        setState(() => _confirmPasswordText = _confirmPasswordController.text);
      }
    });
  }

  void _onEmailChanged(String value) {
    if (_showEmailError) {
      setState(() => _showEmailError = false);
    }

    _emailDebounce?.cancel();
    if (value.trim().isEmpty) return;

    _emailDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        _validateEmailNow();
      }
    });
  }

  void _validateEmailNow() {
    final trimmed = _emailController.text.trim();
    final shouldShowError = trimmed.isNotEmpty && !_isValidEmail(trimmed);
    if (_showEmailError != shouldShowError) {
      setState(() => _showEmailError = shouldShowError);
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _scrollToFocused(animate: false);
  }

  void _scrollToFocused({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusNode? active;
      if (_confirmPasswordFocus.hasFocus) {
        active = _confirmPasswordFocus;
      } else if (_passwordFocus.hasFocus) {
        active = _passwordFocus;
      } else if (_emailFocus.hasFocus) {
        active = _emailFocus;
      }

      if (active?.context != null) {
        Scrollable.ensureVisible(
          active!.context!,
          alignment: 0.45,
          duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool _isValidEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(trimmed);
  }

  bool _isValidPassword(String pass) {
    if (pass.length != 8) return false;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pass);
    final hasLower = RegExp(r'[a-z]').hasMatch(pass);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pass);
    return hasUpper && hasLower && hasDigit;
  }

  Widget _buildRequirementItem(String text, bool isMet) {
    final Color color =
        isMet ? const Color(0xFF86EFAC) : Colors.white.withValues(alpha: 0.72);
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 13.5,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isMet ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordStrengthIndicator(String pass) {
    final hasLength = pass.length == 8;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(pass);
    final hasLower = RegExp(r'[a-z]').hasMatch(pass);
    final hasDigit = RegExp(r'[0-9]').hasMatch(pass);

    final metCount = [hasLength, hasUpper, hasLower, hasDigit]
        .where((isMet) => isMet)
        .length;

    final Color activeColor;
    final String label;

    if (metCount <= 1) {
      activeColor = const Color(0xFFFCA5A5); // merah
      label = 'Belum Memenuhi ($metCount/4)';
    } else if (metCount < 4) {
      activeColor = const Color(0xFFFDE047); // kuning
      label = 'Hampir Memenuhi ($metCount/4)';
    } else {
      activeColor = const Color(0xFF86EFAC); // hijau
      label = 'Memenuhi Syarat';
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: pass.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: metCount == 4
                        ? const Color(0xFF86EFAC).withValues(alpha: 0.6)
                        : Colors.white24,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Progress Bar 4 Segmen + Label Status
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: List.generate(4, (index) {
                              final isFilled = index < metCount;
                              return Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                  height: 5,
                                  margin:
                                      EdgeInsets.only(right: index < 3 ? 5 : 0),
                                  decoration: BoxDecoration(
                                    color:
                                        isFilled ? activeColor : Colors.white24,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(width: 10),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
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
                    const SizedBox(height: 6),
                    // Checklist Syarat
                    _buildRequirementItem(
                      'Tepat 8 karakter (${pass.length}/8)',
                      hasLength,
                    ),
                    _buildRequirementItem('Minimal 1 huruf kapital', hasUpper),
                    _buildRequirementItem('Minimal 1 huruf kecil', hasLower),
                    _buildRequirementItem('Minimal 1 angka', hasDigit),
                  ],
                ),
              ),
            ),
    );
  }

  void _navigateBackToLogin() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  void _handleRegister() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (email.isEmpty && password.isEmpty && confirmPassword.isEmpty) {
      showTopNotif(
        context,
        'Harap isi Email, Password, dan Konfirmasi Password terlebih dahulu.',
        isError: true,
      );
      return;
    }

    if (email.isEmpty) {
      showTopNotif(
        context,
        'Email tidak boleh kosong.',
        isError: true,
      );
      _emailFocus.requestFocus();
      return;
    }

    if (!_isValidEmail(email)) {
      _emailDebounce?.cancel();
      setState(() => _showEmailError = true);
      showTopNotif(
        context,
        'Gunakan format email asli yang valid.',
        isError: true,
      );
      _emailFocus.requestFocus();
      return;
    }

    if (password.isEmpty) {
      showTopNotif(
        context,
        'Password tidak boleh kosong.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (password.length != 8) {
      showTopNotif(
        context,
        'Password harus tepat 8 karakter.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      showTopNotif(
        context,
        'Password wajib mengandung minimal 1 huruf kapital.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      showTopNotif(
        context,
        'Password wajib mengandung huruf kecil.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      showTopNotif(
        context,
        'Password wajib mengandung minimal 1 angka.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (!_isValidPassword(password)) {
      showTopNotif(
        context,
        'Password harus tepat 8 karakter dengan kombinasi huruf kapital, huruf kecil, dan angka.',
        isError: true,
      );
      _passwordFocus.requestFocus();
      return;
    }

    if (confirmPassword.isEmpty) {
      showTopNotif(
        context,
        'Konfirmasi password tidak boleh kosong.',
        isError: true,
      );
      _confirmPasswordFocus.requestFocus();
      return;
    }

    if (password != confirmPassword) {
      showTopNotif(
        context,
        'Konfirmasi password tidak cocok dengan password Anda.',
        isError: true,
      );
      _confirmPasswordFocus.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      await _authService.signUp(email: email, password: password);
      if (mounted) {
        // Dialog Pendaftaran Berhasil
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF072B66),
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: const Color(0xFF64A1F4).withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            title: Text(
              'Pendaftaran Berhasil!',
              style: GoogleFonts.montserrat(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            content: const Text(
              'Tautan verifikasi telah dikirimkan ke alamat Email Anda. Silakan periksa inbox atau spam Email Anda untuk memverifikasi akun sebelum masuk.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
            actions: [
              // Button OK Dialog Pendaftaran
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _navigateBackToLogin();
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  side: BorderSide(
                    color: const Color(0xFF64A1F4).withValues(alpha: 0.45),
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(context, e.toString(), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _emailDebounce?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF0056C6);
    const errorCoral = Color(0xFFFCA5A5);

    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hasConfirmInput = _confirmPasswordText.isNotEmpty;
    final confirmMismatch =
        hasConfirmInput && _confirmPasswordText != _passwordText;

    return Scaffold(
      backgroundColor: primaryBlue,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: isKeyboardOpen
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                24.0,
                16.0,
                24.0,
                isKeyboardOpen ? 100.0 : 32.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Bagian Atas: Logo sejajar LoginScreen (top: 20, 200x200)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: Center(
                                child: Image.asset(
                                  'assets/image/logo.png',
                                  width: 200,
                                  height: 200,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              left: 0,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: Colors.white,
                                ),
                                tooltip: 'Kembali',
                                onPressed: _navigateBackToLogin,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Buat Akun',
                          style: GoogleFonts.montserrat(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Silakan daftar untuk mulai mengelola barang pribadi Anda',
                          style: TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                        const SizedBox(height: 14),

                        // Email
                        Text(
                          'Email',
                          style: TextStyle(
                            color: _showEmailError ? errorCoral : Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextFormField(
                          controller: _emailController,
                          focusNode: _emailFocus,
                          onChanged: _onEmailChanged,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Masukkan Email Anda...',
                            hintStyle: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.12),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: _showEmailError
                                    ? errorCoral
                                    : Colors.white38,
                                width: _showEmailError ? 1.4 : 1.0,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color:
                                    _showEmailError ? errorCoral : Colors.white,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: _showEmailError
                              ? const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_rounded,
                                        color: errorCoral,
                                        size: 14,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Masukkan alamat email yang valid',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: errorCoral,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 10),

                        // Password + Indikator Progress Bar & Checklist
                        const Text(
                          'Password',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextFormField(
                          controller: _passwordController,
                          focusNode: _passwordFocus,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(8),
                          ],
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Masukkan Password Anda...',
                            hintStyle: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.12),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            suffixIconConstraints: const BoxConstraints(
                              minHeight: 38,
                              minWidth: 44,
                            ),
                            suffixIcon: IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.white70,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: Colors.white38),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Colors.white,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                        _buildPasswordStrengthIndicator(_passwordText),
                        const SizedBox(height: 10),

                        // Konfirmasi Password
                        const Text(
                          'Konfirmasi Password',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextFormField(
                          controller: _confirmPasswordController,
                          focusNode: _confirmPasswordFocus,
                          obscureText: _obscureConfirmPassword,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(8),
                          ],
                          onFieldSubmitted: (_) => _handleRegister(),
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Konfirmasi Password Anda...',
                            hintStyle: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.12),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            suffixIconConstraints: const BoxConstraints(
                              minHeight: 38,
                              minWidth: 44,
                            ),
                            suffixIcon: IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.white70,
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: confirmMismatch
                                    ? errorCoral
                                    : Colors.white38,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: confirmMismatch
                                    ? errorCoral
                                    : Colors.white,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Bagian Bawah: Sejajar persis dengan Tombol Masuk & Link Register di LoginScreen
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        children: [
                          MorphLoadingButton(
                            label: 'Daftar',
                            isLoading: _isLoading,
                            onPressed: _handleRegister,
                            backgroundColor: Colors.white,
                            foregroundColor: primaryBlue,
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: GestureDetector(
                              onTap: _navigateBackToLogin,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 4),
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Sudah Punya Akun? ',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: 'Masuk!',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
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