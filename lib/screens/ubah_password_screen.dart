import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/top_notif.dart';
import 'lupa_password_screen.dart';

class UbahPasswordScreen extends StatefulWidget {
  const UbahPasswordScreen({super.key});

  @override
  State<UbahPasswordScreen> createState() => _UbahPasswordScreenState();
}

class _UbahPasswordScreenState extends State<UbahPasswordScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _oldPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSaving = false;
  String _newPasswordText = '';

  @override
  void initState() {
    super.initState();
    _newPasswordController.addListener(() {
      if (_newPasswordText != _newPasswordController.text) {
        setState(() => _newPasswordText = _newPasswordController.text);
      }
    });
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    return _oldPasswordController.text.isNotEmpty ||
        _newPasswordController.text.isNotEmpty ||
        _confirmPasswordController.text.isNotEmpty;
  }

  Future<void> _handleBackPress() async {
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
              Text(
                'Perubahan Belum Disimpan',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Anda memiliki perubahan yang belum disimpan, Apakah Anda yakin ingin keluar tanpa menyimpan?',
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
                            'Lanjutkan ubah',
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

  void _openForgotPasswordFlow() {
    final currentEmail = _auth.currentUser?.email ?? '';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LupaPasswordScreen(initialEmail: currentEmail),
      ),
    );
  }

  bool _isValidNewPassword(String pass) {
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
      missing.add('Wajib 8 karakter (${pass.length}/8)');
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

  Future<void> _submitChangePassword() async {
    final oldPass = _oldPasswordController.text.trim();
    final newPass = _newPasswordController.text.trim();
    final confirmPass = _confirmPasswordController.text.trim();

    if (oldPass.isEmpty) {
      showTopNotif(
        context,
        'Masukkan password lama terlebih dahulu.',
        isError: true,
      );
      return;
    }
    if (newPass.isEmpty) {
      showTopNotif(
        context,
        'Masukkan password baru terlebih dahulu.',
        isError: true,
      );
      return;
    }
    if (newPass.length != 8) {
      showTopNotif(
        context,
        'Password baru harus 8 karakter.',
        isError: true,
      );
      return;
    }
    if (!RegExp(r'[A-Z]').hasMatch(newPass)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung minimal 1 huruf kapital.',
        isError: true,
      );
      return;
    }
    if (!RegExp(r'[a-z]').hasMatch(newPass)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung huruf kecil.',
        isError: true,
      );
      return;
    }
    if (!RegExp(r'[0-9]').hasMatch(newPass)) {
      showTopNotif(
        context,
        'Password baru wajib mengandung minimal 1 angka.',
        isError: true,
      );
      return;
    }
    if (!_isValidNewPassword(newPass)) {
      showTopNotif(
        context,
        'Password baru harus 8 karakter dengan kombinasi huruf kapital, huruf kecil, dan angka.',
        isError: true,
      );
      return;
    }
    if (newPass == oldPass) {
      showTopNotif(
        context,
        'Password baru harus berbeda dari password lama.',
        isError: true,
      );
      return;
    }
    if (newPass != confirmPass) {
      showTopNotif(
        context,
        'Konfirmasi password baru tidak cocok.',
        isError: true,
      );
      return;
    }

    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      showTopNotif(context, 'Sesi pengguna tidak ditemukan.', isError: true);
      return;
    }

    FocusScope.of(context).unfocus();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool? shouldChange = await showDialog<bool>(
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
                'Konfirmasi Ubah Password',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Apakah Anda yakin ingin mengubah password baru ini?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                  height: 1.45,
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
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Ubah Password',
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

    if (shouldChange != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: oldPass,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPass);

      if (mounted) {
        showTopNotif(context, 'Password berhasil diperbarui.');
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        String message = 'Gagal mengubah password: ${e.message}';
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          message = 'Password lama yang Anda masukkan salah.';
        } else if (e.code == 'weak-password') {
          message = 'Password baru terlalu lemah.';
        }
        showTopNotif(context, message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    required bool isDark,
    required bool obscure,
    required VoidCallback onToggleObscure,
  }) {
    final fillColor =
        isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6);
    final borderColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade400;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13.5, color: Colors.grey.shade500),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      suffixIcon: IconButton(
        onPressed: onToggleObscure,
        icon: Icon(
          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 20,
          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF004AAD), width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF004AAD);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF121212) : const Color(0xFFF3F4F6);
    final textPrimary = isDark ? Colors.white : Colors.black87;
    final textSecondary =
        isDark ? Colors.grey.shade400 : Colors.grey.shade700;
    final accentBlue = isDark ? const Color(0xFF60A5FA) : primaryBlue;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPress();
      },
      child: Scaffold(
        backgroundColor: bgColor,
        // AppBar Ubah Password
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
            'Ubah Password',
            style: GoogleFonts.montserrat(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Input Password Lama
                Text(
                  'Password Lama',
                  style: GoogleFonts.montserrat(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _oldPasswordController,
                  obscureText: _obscureOld,
                  enabled: !_isSaving,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(8),
                  ],
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _inputDecoration(
                    hint: 'Masukkan password lama...',
                    isDark: isDark,
                    obscure: _obscureOld,
                    onToggleObscure: () =>
                        setState(() => _obscureOld = !_obscureOld),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: _isSaving ? null : _openForgotPasswordFlow,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        'Lupa Password?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: accentBlue,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Input Password Baru
                Text(
                  'Password Baru',
                  style: GoogleFonts.montserrat(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newPasswordController,
                  obscureText: _obscureNew,
                  enabled: !_isSaving,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(8),
                  ],
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _inputDecoration(
                    hint: 'Masukkan password baru...',
                    isDark: isDark,
                    obscure: _obscureNew,
                    onToggleObscure: () =>
                        setState(() => _obscureNew = !_obscureNew),
                  ),
                ),
                _buildPasswordStrengthIndicator(_newPasswordText, isDark),
                const SizedBox(height: 16),

                // Input Konfirmasi Password Baru
                Text(
                  'Konfirmasi Password Baru',
                  style: GoogleFonts.montserrat(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirm,
                  enabled: !_isSaving,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(8),
                  ],
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _inputDecoration(
                    hint: 'Konfirmasi password baru...',
                    isDark: isDark,
                    obscure: _obscureConfirm,
                    onToggleObscure: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Syarat Kata Sandi Baru',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                _buildRequirementItem(
                  'Wajib 8 karakter',
                  textSecondary,
                ),
                const SizedBox(height: 3),
                _buildRequirementItem(
                  'Kombinasi huruf kapital, huruf kecil, dan angka',
                  textSecondary,
                ),
                const SizedBox(height: 3),
                _buildRequirementItem(
                  'Berbeda dari sandi lama',
                  textSecondary,
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            // Button Ubah Password
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _submitChangePassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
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
                        'Ubah Password',
                        style: GoogleFonts.montserrat(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequirementItem(String text, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '•  ',
            style: TextStyle(
              fontSize: 12.5,
              color: textColor,
              height: 1.35,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                color: textColor,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}