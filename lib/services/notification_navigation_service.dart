import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/detail_jadwal_screen.dart';
import '../screens/navbar_screen.dart';

/// Koordinator tunggal untuk navigasi dari ketukan notifikasi.
///
/// Semua payload (cold start maupun background) dikumpulkan lebih dulu sampai
/// aplikasi benar-benar siap: splash selesai memilih halaman awal dan navigator
/// tersedia. Dengan begitu tidak ada balapan antara timer splash dan handler
/// notifikasi, payload tidak hilang saat navigator belum siap, dan navigasi
/// tidak dijalankan dua kali untuk payload yang sama.
class NotificationNavigationService {
  NotificationNavigationService._internal();

  static final NotificationNavigationService instance =
      NotificationNavigationService._internal();

  static const String _defaultPayload = 'open_notifikasi';
  static const Duration _duplicateWindow = Duration(seconds: 2);

  final List<String> _pendingPayloads = <String>[];

  NavigatorState? _navigator;
  bool _appReady = false;
  bool _isNavigating = false;

  String? _lastHandledPayload;
  DateTime? _lastHandledAt;

  bool get hasPendingPayload => _pendingPayloads.isNotEmpty;

  /// Menerima payload dari [NotificationService]. Payload selalu diantrekan
  /// dulu; navigasi baru dijalankan saat aplikasi siap.
  void handlePayload(String? payload) {
    final normalized = _normalize(payload);

    if (_isDuplicate(normalized)) return;

    // Hindari antrean ganda untuk payload yang sama.
    if (_pendingPayloads.contains(normalized)) return;

    _pendingPayloads.add(normalized);
    _drainQueue();
  }

  /// Dipanggil sekali oleh splash setelah halaman awal dipilih. Ini menjadi
  /// gerbang tunggal sehingga timer splash dan handler notifikasi tidak saling
  /// mendahului.
  void markAppReady(NavigatorState navigator) {
    _navigator = navigator;
    _appReady = true;
    _drainQueue();
  }

  /// Buang payload lama (mis. cold start saat belum login) agar tidak tereksekusi
  /// setelah pengguna berpindah sesi.
  void clearPendingPayloads() {
    _pendingPayloads.clear();
  }

  String _normalize(String? payload) {
    final value = payload?.trim();
    if (value == null || value.isEmpty) return _defaultPayload;
    return value;
  }

  bool _isDuplicate(String payload) {
    final lastAt = _lastHandledAt;
    if (lastAt == null || _lastHandledPayload != payload) return false;
    return DateTime.now().difference(lastAt) < _duplicateWindow;
  }

  Future<void> _drainQueue() async {
    if (!_appReady || _isNavigating || _pendingPayloads.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !user.emailVerified) {
      // Tidak ada sesi aktif. Alur startup sudah mengarahkan ke halaman aman
      // (onboarding/login); payload dibuang agar tidak dieksekusi terlambat.
      _pendingPayloads.clear();
      return;
    }

    final navigator = _navigator;
    if (navigator == null || !navigator.mounted) {
      // Navigator belum siap; payload tetap tersimpan untuk percobaan berikutnya.
      return;
    }

    final payload = _pendingPayloads.removeAt(0);
    if (_isDuplicate(payload)) {
      // Payload yang masuk saat navigasi sebelumnya berjalan dan identik
      // diabaikan agar tidak terjadi retry navigasi ganda.
      if (_pendingPayloads.isNotEmpty) {
        _drainQueue();
      }
      return;
    }

    _isNavigating = true;

    try {
      await _navigate(navigator, user, payload);
      _lastHandledPayload = payload;
      _lastHandledAt = DateTime.now();
    } finally {
      _isNavigating = false;
    }

    // Proses payload berikutnya (jika ada) setelah navigasi selesai.
    if (_pendingPayloads.isNotEmpty) {
      _drainQueue();
    }
  }

  Future<void> _navigate(
    NavigatorState navigator,
    User user,
    String payload,
  ) async {
    Map<String, dynamic>? scheduleData;
    String? scheduleId;

    if (payload != _defaultPayload) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('schedules')
            .doc(payload)
            .get();

        final data = doc.data();
        // Jadwal yang sudah dihapus atau selesai tidak dibuka detailnya.
        if (doc.exists && data != null && !_isScheduleDone(data)) {
          scheduleId = doc.id;
          scheduleData = data;
        }
      } catch (e) {
        debugPrint('Gagal mengambil detail jadwal dari notifikasi: $e');
      }
    }

    if (!navigator.mounted) return;

    // Selalu pasang tab Jadwal sebagai halaman dasar. Ini juga menjadi halaman
    // aman ketika payload kosong, jadwal sudah dihapus, atau jadwal selesai.
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const NavbarScreen(initialIndex: 1),
      ),
      (route) => false,
    );

    if (scheduleId == null || scheduleData == null) return;

    navigator.push(
      MaterialPageRoute(
        builder: (_) => DetailJadwalScreen(
          scheduleId: scheduleId!,
          data: scheduleData!,
        ),
      ),
    );
  }

  bool _isScheduleDone(Map<String, dynamic> data) {
    if (data['isCompleted'] == true) return true;
    final status = data['status']?.toString().toLowerCase();
    return status == 'completed' || status == 'selesai';
  }
}
