import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'notification_service.dart';

class DuplicateScheduleException implements Exception {
  final String message;
  DuplicateScheduleException(this.message);

  @override
  String toString() => message;
}

class JadwalService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const List<String> _bulanSingkat = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Pengguna belum login.');
    }
    return user.uid;
  }

  CollectionReference get _schedulesRef =>
      _firestore.collection('users').doc(_uid).collection('schedules');

  CollectionReference get _assetsRef =>
      _firestore.collection('users').doc(_uid).collection('assets');

  String _formatRupiah(num value) {
    final digits = value.round().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return 'Rp ${buffer.toString()}';
  }

  String _formatTanggalIndo(DateTime date) {
    return '${date.day} ${_bulanSingkat[date.month]} ${date.year}';
  }

  static List<String> parseMaintenanceTypes(Map<String, dynamic> data) {
    final rawList = data['maintenanceTypes'];
    if (rawList is List && rawList.isNotEmpty) {
      return rawList
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final rawStr = (data['maintenanceType'] ?? 'Perawatan').toString().trim();
    if (rawStr.isEmpty) return ['Perawatan'];
    return rawStr
        .split('&')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static String formatMaintenanceTypes(List<String> types) {
    final cleaned =
        types.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (cleaned.isEmpty) return 'Perawatan';
    return cleaned.join(' & ');
  }

  Future<void> _cekDuplikatJadwal({
    required String assetId,
    required String assetName,
    required String title,
    required DateTime scheduledAt,
    required List<String> maintenanceTypes,
    String? excludeScheduleId,
  }) async {
    final snap = await _schedulesRef
        .where('status', isEqualTo: 'pending')
        .where('assetId', isEqualTo: assetId)
        .get();

    final normalizedTitle = title.trim().toLowerCase();
    final newTypesLower =
        maintenanceTypes.map((e) => e.trim().toLowerCase()).toSet();

    for (final doc in snap.docs) {
      if (excludeScheduleId != null && doc.id == excludeScheduleId) continue;

      final data = doc.data() as Map<String, dynamic>? ?? {};
      final ts = data['scheduledAt'] as Timestamp?;
      if (ts == null) continue;

      final existingDt = ts.toDate();
      final isSameDay = existingDt.year == scheduledAt.year &&
          existingDt.month == scheduledAt.month &&
          existingDt.day == scheduledAt.day;

      if (!isSameDay) continue;

      final isSameMinute = existingDt.hour == scheduledAt.hour &&
          existingDt.minute == scheduledAt.minute;

      final existingTitle =
          (data['title'] ?? '').toString().trim().toLowerCase();
      final existingTypesLower = parseMaintenanceTypes(data)
          .map((e) => e.trim().toLowerCase())
          .toSet();
      final hasOverlappingType =
          newTypesLower.intersection(existingTypesLower).isNotEmpty;

      // 1. Bentrok persis di tanggal & jam yang sama untuk barang yang sama
      if (isSameMinute && (existingTitle == normalizedTitle || hasOverlappingType)) {
        final jamStr =
            '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')} WIB';
        throw DuplicateScheduleException(
          'Jadwal serupa untuk "$assetName" sudah ada pada tanggal & jam $jamStr.',
        );
      }

      // 2. Judul dan jenis perawatan persis sama di hari yang sama
      if (existingTitle == normalizedTitle && hasOverlappingType) {
        throw DuplicateScheduleException(
          'Jadwal "$title" dengan jenis yang sama untuk "$assetName" sudah terjadwal pada hari tersebut.',
        );
      }
    }
  }

  // Stream daftar jadwal aktif
  Stream<QuerySnapshot> streamJadwalAktif() {
    if (_auth.currentUser == null) return const Stream.empty();
    return _schedulesRef.where('status', isEqualTo: 'pending').snapshots();
  }

  // Stream daftar barang milik pengguna untuk dropdown
  Stream<QuerySnapshot> streamDaftarBarang() {
    if (_auth.currentUser == null) return const Stream.empty();
    return _assetsRef.orderBy('name', descending: false).snapshots();
  }

  // Tambah jadwal baru + validasi anti-duplikat + pengingat notifikasi lokal
  Future<void> tambahJadwal({
    required String title,
    required String assetId,
    required String assetName,
    required DateTime scheduledAt,
    required List<String> maintenanceTypes,
    double estimatedCost = 0,
    String notes = '',
  }) async {
    final cleanTitle = title.trim();
    final formattedType = formatMaintenanceTypes(maintenanceTypes);

    await _cekDuplikatJadwal(
      assetId: assetId,
      assetName: assetName,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: maintenanceTypes,
    );

    final docRef = await _schedulesRef.add({
      'title': cleanTitle,
      'assetId': assetId,
      'assetName': assetName,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'maintenanceType': formattedType,
      'maintenanceTypes': maintenanceTypes,
      'estimatedCost': estimatedCost,
      'notes': notes.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await NotificationService.instance.scheduleMaintenanceReminder(
      scheduleId: docRef.id,
      title: cleanTitle,
      assetName: assetName,
      maintenanceType: formattedType,
      scheduledAt: scheduledAt,
    );
  }

  // Perbarui detail jadwal + validasi anti-duplikat + pengingat notifikasi lokal
  Future<void> updateJadwal({
    required String scheduleId,
    required String title,
    required String assetId,
    required String assetName,
    required DateTime scheduledAt,
    required List<String> maintenanceTypes,
    double estimatedCost = 0,
    String notes = '',
  }) async {
    final cleanTitle = title.trim();
    final formattedType = formatMaintenanceTypes(maintenanceTypes);

    await _cekDuplikatJadwal(
      assetId: assetId,
      assetName: assetName,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: maintenanceTypes,
      excludeScheduleId: scheduleId,
    );

    await _schedulesRef.doc(scheduleId).update({
      'title': cleanTitle,
      'assetId': assetId,
      'assetName': assetName,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'maintenanceType': formattedType,
      'maintenanceTypes': maintenanceTypes,
      'estimatedCost': estimatedCost,
      'notes': notes.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await NotificationService.instance.scheduleMaintenanceReminder(
      scheduleId: scheduleId,
      title: cleanTitle,
      assetName: assetName,
      maintenanceType: formattedType,
      scheduledAt: scheduledAt,
    );
  }

  // Hapus jadwal + batalkan pengingat notifikasi lokal
  Future<void> hapusJadwal(String scheduleId) async {
    await _schedulesRef.doc(scheduleId).delete();
    await NotificationService.instance.cancelMaintenanceReminder(scheduleId);
  }

  // Tandai jadwal selesai, batalkan notifikasi, dan pindahkan ke riwayat perawatan aset
  Future<void> tandaiSelesai({
    required String scheduleId,
    required Map<String, dynamic> scheduleData,
  }) async {
    final batch = _firestore.batch();
    final scheduleDoc = _schedulesRef.doc(scheduleId);

    final num rawEstimate = (scheduleData['estimatedCost'] as num?) ?? 0;
    final double finalCost = rawEstimate.toDouble();

    batch.update(scheduleDoc, {
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final String assetId = (scheduleData['assetId'] ?? '').toString();
    final String notes = (scheduleData['notes'] ?? '').toString().trim();
    final String title = (scheduleData['title'] ?? '').toString();
    final String detailText = notes.isNotEmpty ? notes : title;
    final List<String> parsedTypes = parseMaintenanceTypes(scheduleData);
    final String formattedType = formatMaintenanceTypes(parsedTypes);

    if (assetId.isNotEmpty) {
      final assetRef = _assetsRef.doc(assetId);
      final maintenanceDoc = assetRef.collection('maintenance_history').doc();

      batch.set(maintenanceDoc, {
        'userId': _uid,
        'scheduleId': scheduleId,
        'title': title,
        'assetId': assetId,
        'assetName': scheduleData['assetName'] ?? '',
        'maintenanceType': formattedType,
        'maintenanceTypes': parsedTypes,
        'cost': finalCost,
        'detail': detailText,
        'notes': notes,
        'completedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.update(assetRef, {
        'lastMaintenance': _formatTanggalIndo(DateTime.now()),
        'lastMaintenanceCost': _formatRupiah(finalCost),
        if (detailText.isNotEmpty) 'maintenanceDetail': detailText,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
    await NotificationService.instance.cancelMaintenanceReminder(scheduleId);
  }
}