import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/otp_service.dart';
import '../utils/morph_loading_button.dart';
import '../utils/top_notif.dart';

class VerifOtpScreen extends StatefulWidget {
  const VerifOtpScreen({super.key});

  @override
  State<VerifOtpScreen> createState() => _VerifOtpScreenState();
}

class _VerifOtpScreenState extends State<VerifOtpScreen>
    with TickerProviderStateMixin {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final OtpService _otpService = OtpService();

  late final List<AnimationController> _popControllers;
  late final List<Animation<double>> _popAnimations;
  late final AnimationController _shakeController;

  bool _isLoading = false;
  bool _hasError = false;
  bool _isSuccess = false;

  String get _email =>
      (ModalRoute.of(context)?.settings.arguments as String?) ?? '';

  @override
  void initState() {
    super.initState();

    _popControllers = List.generate(
      6,
      (_) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 220),
      ),
    );

    _popAnimations = _popControllers.map((controller) {
      return TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 1.16)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 50,
        ),
        TweenSequenceItem(
          tween: Tween(begin: 1.16, end: 1.0)
              .chain(CurveTween(curve: Curves.easeInOut)),
          weight: 50,
        ),
      ]).animate(controller);
    }).toList();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    for (final node in _focusNodes) {
      node.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  void _triggerPop(int index) {
    _popControllers[index].forward(from: 0.0);
  }

  void _triggerErrorShake() {
    HapticFeedback.heavyImpact();
    setState(() {
      _hasError = true;
      _isSuccess = false;
    });
    _shakeController.forward(from: 0.0);
  }

  void _onOtpBoxChanged(int index, String value) {
    if (_isSuccess) return;

    if (_hasError) {
      setState(() => _hasError = false);
    }

    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
      for (int i = 0; i < 6; i++) {
        if (i < digits.length) {
          _controllers[i].text = digits[i];
          _triggerPop(i);
        } else {
          _controllers[i].clear();
        }
      }
      if (digits.length >= 6) {
        _focusNodes[5].unfocus();
      } else if (digits.isNotEmpty) {
        _focusNodes[digits.length].requestFocus();
      }
      setState(() {});
      return;
    }

    if (value.isNotEmpty) {
      _triggerPop(index);
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    } else if (index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _handleVerify() async {
    if (_isSuccess) return;

    final otp = _controllers.map((c) => c.text).join();
    if (otp.length < 6) {
      _triggerErrorShake();
      showTopNotif(
        context,
        'Silakan masukkan 6 digit kode OTP secara lengkap.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      await Future.wait([
        _otpService.verifyOtp(_email, otp),
        Future.delayed(const Duration(milliseconds: 550)),
      ]);

      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _isLoading = false;
          _isSuccess = true;
        });

        // Efek pop serentak pada seluruh kotak hijau
        for (int i = 0; i < 6; i++) {
          _triggerPop(i);
        }

        await Future.delayed(const Duration(milliseconds: 500));

        if (mounted) {
          Navigator.pushReplacementNamed(
            context,
            '/passwordBaru',
            arguments: _email,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _triggerErrorShake();
        showTopNotif(
          context,
          e.toString().replaceAll('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _handleResend() async {
    if (_email.isEmpty || _isSuccess) return;

    try {
      await _otpService.sendOtpToEmail(_email);
      if (mounted) {
        setState(() => _hasError = false);
        showTopNotif(
          context,
          'Kode OTP baru telah dikirim ulang ke email Anda.',
        );
      }
    } catch (e) {
      if (mounted) {
        showTopNotif(
          context,
          e.toString().replaceAll('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    for (final popCtrl in _popControllers) {
      popCtrl.dispose();
    }
    _shakeController.dispose();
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
    final boxFillColor =
        isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade200;
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;
    final successGreen =
        isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A);
    final errorColor =
        isDark ? const Color(0xFFFCA5A5) : Colors.red.shade600;

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: false,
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
                      Icons.chat_bubble_outline_rounded,
                      size: 80,
                      color: textPrimary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Masukkan Kode OTP',
                      style: GoogleFonts.montserrat(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Masukkan 6 digit kode OTP yang telah dikirimkan ke email Anda.',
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
              Text(
                'Masukkan Kode 6 digit OTP',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: _hasError
                      ? errorColor
                      : (_isSuccess ? successGreen : textPrimary),
                ),
              ),
              const SizedBox(height: 16),

              // Deretan 6 Kotak OTP: Biru saat input, Merah + Shake saat salah, Hijau penuh saat berhasil
              AnimatedBuilder(
                animation: _shakeController,
                builder: (context, child) {
                  final progress = _shakeController.value;
                  final offsetX =
                      math.sin(progress * math.pi * 6) * 10 * (1 - progress);
                  return Transform.translate(
                    offset: Offset(offsetX, 0),
                    child: child,
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(6, (index) {
                    final hasDigit = _controllers[index].text.isNotEmpty;
                    final isFocused = _focusNodes[index].hasFocus;
                    final isActive = isFocused || hasDigit;

                    Color borderColor = Colors.transparent;
                    Color fillColor = boxFillColor;
                    Color digitColor = textPrimary;

                    if (_isSuccess) {
                      borderColor = successGreen;
                      fillColor = successGreen.withValues(alpha: 0.16);
                      digitColor = successGreen;
                    } else if (_hasError) {
                      borderColor = errorColor;
                      fillColor = errorColor.withValues(alpha: 0.12);
                      digitColor = errorColor;
                    } else if (isActive) {
                      borderColor = accentBlue;
                    }

                    return ScaleTransition(
                      scale: _popAnimations[index],
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 46,
                        height: 52,
                        decoration: BoxDecoration(
                          color: fillColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: borderColor,
                            width: (_isSuccess || _hasError || isActive)
                                ? 1.6
                                : 1.0,
                          ),
                        ),
                        child: Center(
                          child: TextField(
                            controller: _controllers[index],
                            focusNode: _focusNodes[index],
                            readOnly: _isSuccess || _isLoading,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            cursorColor: accentBlue,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: digitColor,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isCollapsed: true,
                            ),
                            onChanged: (value) =>
                                _onOtpBoxChanged(index, value),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: GestureDetector(
                  onTap: _handleResend,
                  child: Text(
                    'Tidak menerima kode? Kirim Ulang',
                    style: TextStyle(
                      color: accentBlue,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
          child: MorphLoadingButton(
            label: 'Verifikasi Kode',
            isLoading: _isLoading,
            onPressed: _handleVerify,
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
          ),
        ),
      ),
    );
  }
}