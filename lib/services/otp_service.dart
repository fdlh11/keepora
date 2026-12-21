import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class OtpService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Kredensial EmailJS
  static const String _serviceId = 'service_tyymoyy';
  static const String _templateId = 'template_oz33uq5';
  static const String _publicKey = 'kzO2j_1GpbQArup1F';

  // URL Backend Vercel untuk memperbarui password Firebase Auth
  static const String _resetApiUrl = 'https://keepora-api.vercel.app/api/reset-password';

  // Batas waktu request & cooldown sederhana di sisi client
  static const Duration _requestTimeout = Duration(seconds: 15);
  static const Duration _sendCooldown = Duration(seconds: 60);
  static const int _maxVerifyAttempts = 5;

  static final Map<String, DateTime> _lastSentAtByEmail = {};
  static final Map<String, int> _verifyAttemptsByEmail = {};

  String _normalizeEmail(String email) => email.trim().toLowerCase();

  DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    return null;
  }

  String _extractErrorMessage(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) {
        final msg = (decoded['error'] as String).trim();
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {
      // Abaikan jika body bukan JSON valid
    }
    return fallback;
  }

  // Generate OTP 6 digit, simpan ke Firestore, dan kirim via EmailJS
  Future<void> sendOtpToEmail(String email) async {
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail.isEmpty) {
      throw Exception('Email tidak boleh kosong.');
    }

    final now = DateTime.now();
    final lastSent = _lastSentAtByEmail[normalizedEmail];
    if (lastSent != null) {
      final elapsed = now.difference(lastSent);
      if (elapsed < _sendCooldown) {
        final remaining = (_sendCooldown - elapsed).inSeconds;
        throw Exception(
          'Tunggu $remaining detik sebelum mengirim ulang kode OTP.',
        );
      }
    }

    final userQuery = await _firestore
        .collection('users')
        .where('email', isEqualTo: normalizedEmail)
        .limit(1)
        .get()
        .timeout(
          _requestTimeout,
          onTimeout: () => throw Exception('Koneksi ke server habis waktu. Coba lagi.'),
        );

    if (userQuery.docs.isEmpty) {
      throw Exception('Email tidak terdaftar pada sistem Keepora.');
    }

    final otpCode = (100000 + Random.secure().nextInt(900000)).toString();
    final expiresAt = now.add(const Duration(minutes: 5));

    await _firestore
        .collection('password_resets')
        .doc(normalizedEmail)
        .set({
          'otp': otpCode,
          'expiresAt': Timestamp.fromDate(expiresAt),
          'verified': false,
          'createdAt': Timestamp.fromDate(now),
        })
        .timeout(
          _requestTimeout,
          onTimeout: () => throw Exception('Gagal menyimpan permintaan OTP. Coba lagi.'),
        );

    try {
      final response = await http
          .post(
            Uri.parse('https://api.emailjs.com/api/v1.0/email/send'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'service_id': _serviceId,
              'template_id': _templateId,
              'user_id': _publicKey,
              'template_params': {
                'to_email': normalizedEmail,
                'otp_code': otpCode,
              },
            }),
          )
          .timeout(
            _requestTimeout,
            onTimeout: () =>
                throw Exception('Pengiriman email OTP habis waktu. Silakan coba lagi.'),
          );

      if (response.statusCode != 200) {
        throw Exception('Gagal mengirim email OTP (${response.statusCode}).');
      }

      _lastSentAtByEmail[normalizedEmail] = DateTime.now();
      _verifyAttemptsByEmail.remove(normalizedEmail);
    } on TimeoutException {
      throw Exception('Pengiriman email OTP habis waktu. Silakan coba lagi.');
    }
  }

  // Verifikasi kecocokan dan masa berlaku kode OTP
  Future<bool> verifyOtp(String email, String inputOtp) async {
    final normalizedEmail = _normalizeEmail(email);
    final sanitizedOtp = inputOtp.trim();

    if (normalizedEmail.isEmpty || sanitizedOtp.isEmpty) {
      throw Exception('Email dan kode OTP tidak boleh kosong.');
    }

    final attempts = _verifyAttemptsByEmail[normalizedEmail] ?? 0;
    if (attempts >= _maxVerifyAttempts) {
      throw Exception(
        'Terlalu banyak percobaan salah. Silakan kirim ulang kode OTP baru.',
      );
    }

    final docRef = _firestore.collection('password_resets').doc(normalizedEmail);
    final doc = await docRef.get().timeout(
          _requestTimeout,
          onTimeout: () =>
              throw Exception('Koneksi verifikasi OTP habis waktu. Coba lagi.'),
        );

    if (!doc.exists) {
      throw Exception('Permintaan OTP tidak ditemukan.');
    }

    final data = doc.data();
    if (data == null) {
      throw Exception('Data OTP tidak valid. Silakan kirim ulang kode OTP.');
    }

    final alreadyVerified = data['verified'] == true;
    if (alreadyVerified) {
      throw Exception('Kode OTP ini sudah pernah digunakan. Silakan kirim ulang.');
    }

    final rawOtp = data['otp'];
    final savedOtp = rawOtp is String ? rawOtp.trim() : null;
    final expiresAt = _parseTimestamp(data['expiresAt']);

    if (savedOtp == null || savedOtp.isEmpty || expiresAt == null) {
      throw Exception('Data OTP rusak atau tidak lengkap. Silakan kirim ulang.');
    }

    if (DateTime.now().isAfter(expiresAt)) {
      throw Exception('Kode OTP telah kedaluwarsa. Silakan kirim ulang.');
    }

    if (savedOtp != sanitizedOtp) {
      _verifyAttemptsByEmail[normalizedEmail] = attempts + 1;
      final remaining = _maxVerifyAttempts - (attempts + 1);
      if (remaining > 0) {
        throw Exception(
          'Kode OTP yang Anda masukkan salah. Sisa percobaan: $remaining.',
        );
      }
      throw Exception(
        'Terlalu banyak percobaan salah. Silakan kirim ulang kode OTP baru.',
      );
    }

    await docRef.update({'verified': true}).timeout(
          _requestTimeout,
          onTimeout: () =>
              throw Exception('Gagal memperbarui status verifikasi OTP. Coba lagi.'),
        );

    _verifyAttemptsByEmail.remove(normalizedEmail);
    return true;
  }

  // Perbarui password akun di Firebase Auth melalui endpoint Vercel
  Future<void> updatePasswordWithOtp(String email, String newPassword) async {
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail.isEmpty) {
      throw Exception('Email tidak boleh kosong.');
    }
    if (newPassword.trim().length < 6) {
      throw Exception('Kata sandi baru minimal 6 karakter.');
    }

    final response = await http
        .post(
          Uri.parse(_resetApiUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': normalizedEmail,
            'newPassword': newPassword,
          }),
        )
        .timeout(
          _requestTimeout,
          onTimeout: () =>
              throw Exception('Permintaan reset kata sandi habis waktu. Coba lagi.'),
        );

    if (response.statusCode != 200) {
      throw Exception(
        _extractErrorMessage(response.body, 'Gagal memperbarui kata sandi.'),
      );
    }

    // Bersihkan dokumen OTP setelah password berhasil diganti (best-effort)
    try {
      await _firestore
          .collection('password_resets')
          .doc(normalizedEmail)
          .delete()
          .timeout(_requestTimeout);
    } catch (_) {
      // Tidak menggagalkan proses karena password sudah berhasil diperbarui
    }

    _verifyAttemptsByEmail.remove(normalizedEmail);
    _lastSentAtByEmail.remove(normalizedEmail);
  }
}