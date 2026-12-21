import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/otp_service.dart';
import '../utils/morph_loading_button.dart';
import '../utils/top_notif.dart';

class LupaPasswordScreen extends StatefulWidget {
  final String? initialEmail;

  const LupaPasswordScreen({
    super.key,
    this.initialEmail,
  });

  @override
  State<LupaPasswordScreen> createState() => _LupaPasswordScreenState();
}

class _LupaPasswordScreenState extends State<LupaPasswordScreen> {
  late final TextEditingController _emailController;
  final FocusNode _emailFocus = FocusNode();
  final OtpService _otpService = OtpService();

  Timer? _emailDebounce;
  bool _isLoading = false;
  bool _showEmailError = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus) {
        _emailDebounce?.cancel();
        _validateEmailNow();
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

  bool _isValidEmail(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(trimmed);
  }

  void _handleSendReset() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      showTopNotif(
        context,
        'Silakan masukkan alamat email Anda terlebih dahulu.',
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
        'Silakan masukkan alamat email Anda yang valid.',
        isError: true,
      );
      _emailFocus.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      await _otpService.sendOtpToEmail(email);
      if (mounted) {
        showTopNotif(
          context,
          'Kode OTP 6 digit telah dikirimkan ke email Anda.',
        );
        Navigator.pushNamed(context, '/verifOTP', arguments: email);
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
    _emailDebounce?.cancel();
    _emailController.dispose();
    _emailFocus.dispose();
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
    final errorColor =
        isDark ? const Color(0xFFFCA5A5) : Colors.red.shade700;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: false,
      // AppBar Lupa Password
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
                      Icons.warning_amber_rounded,
                      size: 100,
                      color: textPrimary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Lupa Password?',
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Masukkan Email akun Anda untuk menerima kode OTP pemulihan password.',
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
              // Input Email
              Text(
                'Email',
                style: TextStyle(
                  color: _showEmailError ? errorColor : textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                focusNode: _emailFocus,
                onChanged: _onEmailChanged,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSendReset(),
                style: TextStyle(color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Masukkan Email Anda...',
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
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: _showEmailError
                        ? BorderSide(color: errorColor, width: 1.4)
                        : BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _showEmailError ? errorColor : primaryBlue,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: _showEmailError
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_rounded,
                              color: errorColor,
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Masukkan alamat email yang valid',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: errorColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
          child: MorphLoadingButton(
            label: 'Verifikasi Email',
            isLoading: _isLoading,
            onPressed: _handleSendReset,
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
          ),
        ),
      ),
    );
  }
}