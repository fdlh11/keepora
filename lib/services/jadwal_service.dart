import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/maintenance_types.dart';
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

  /// Koleksi internal berisi "slot" unik jadwal.
  ///
  /// Satu dokumen slot mewakili satu kombinasi yang tidak boleh muncul dua
  /// kali (mis. menit + judul atau hari + judul + jenis). Slot ditulis di
  /// dalam transaksi bersama dokumen jadwal sehingga dua permintaan yang
  /// berjalan bersamaan tidak dapat sama-sama lolos dari pengecekan duplikat.
  CollectionReference get _slotsRef =>
      _firestore.collection('users').doc(_uid).collection('schedule_slots');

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
    return MaintenanceTypes.parse(data);
  }

  static String formatMaintenanceTypes(List<String> types) {
    return MaintenanceTypes.format(types);
  }

  // ---- Helper deteksi duplikat & slot unik ----

  static bool _isPendingStatus(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().trim().toLowerCase();
    if (status.isNotEmpty) return status == 'pending';
    // Data lama belum memiliki field status; gunakan isCompleted.
    return data['isCompleted'] != true;
  }

  /// Hash 32-bit FNV-1a yang stabil antar sesi/server untuk membentuk ID slot.
  String _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}$month$day';
  }

  /// Menghasilkan ID slot untuk aturan duplikat:
  /// 1. Tanggal & jam (menit) sama untuk barang yang sama dengan judul sama
  ///    atau jenis perawatan yang beririsan.
  /// 2. Tanggal sama untuk barang yang sama dengan judul sama dan jenis
  ///    perawatan yang beririsan.
  List<String> _slotIdsFor({
    required String assetId,
    required String title,
    required DateTime scheduledAt,
    required List<String> maintenanceTypes,
  }) {
    final normalizedTitle = title.trim().toLowerCase();
    final minuteKey =
        (scheduledAt.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute)
            .toString();
    final titleHash = _stableHash(normalizedTitle);
    final dayKey = _dateKey(scheduledAt);

    final ids = <String>{'m_${assetId}_${minuteKey}_t_$titleHash'};
    for (final rawType in maintenanceTypes) {
      final type = rawType.trim().toLowerCase();
      if (type.isEmpty) continue;
      final typeHash = _stableHash(type);
      ids.add('m_${assetId}_${minuteKey}_k_$typeHash');
      ids.add('d_${assetId}_${dayKey}_t_${titleHash}_k_$typeHash');
    }
    return ids.toList(growable: false);
  }

  List<String> _slotIdsFromData(Map<String, dynamic> data) {
    if (data.containsKey('slotIds')) {
      final raw = data['slotIds'];
      if (raw is Iterable) {
        return raw
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }
      return const <String>[];
    }

    // Jadwal lama yang dibuat sebelum fitur slot ada: hitung ulang dari data.
    final ts = data['scheduledAt'];
    if (ts is! Timestamp) return const <String>[];
    return _slotIdsFor(
      assetId: (data['assetId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      scheduledAt: ts.toDate(),
      maintenanceTypes: parseMaintenanceTypes(data),
    );
  }

  /// Mengembalikan pesan duplikat bila [existing] bentrok dengan jadwal baru,
  /// atau null bila aman.
  String? _conflictMessage({
    required Map<String, dynamic> existing,
    required DateTime scheduledAt,
    required String normalizedTitle,
    required String rawTitle,
    required Set<String> newTypesLower,
    required String assetName,
  }) {
    final ts = existing['scheduledAt'];
    if (ts is! Timestamp) return null;

    final existingDt = ts.toDate();
    final isSameDay = existingDt.year == scheduledAt.year &&
        existingDt.month == scheduledAt.month &&
        existingDt.day == scheduledAt.day;
    if (!isSameDay) return null;

    final isSameMinute =
        existingDt.hour == scheduledAt.hour && existingDt.minute == scheduledAt.minute;
    final existingTitle =
        (existing['title'] ?? '').toString().trim().toLowerCase();
    final existingTypesLower = parseMaintenanceTypes(existing)
        .map((e) => e.trim().toLowerCase())
        .toSet();
    final hasOverlappingType =
        newTypesLower.intersection(existingTypesLower).isNotEmpty;

    // 1. Bentrok persis di tanggal & jam yang sama untuk barang yang sama
    if (isSameMinute &&
        (existingTitle == normalizedTitle || hasOverlappingType)) {
      final jamStr =
          '${scheduledAt.hour.toString().padLeft(2, '0')}:${scheduledAt.minute.toString().padLeft(2, '0')} WIB';
      return 'Jadwal serupa untuk "$assetName" sudah ada pada tanggal & jam $jamStr.';
    }

    // 2. Judul dan jenis perawatan persis sama di hari yang sama
    if (existingTitle == normalizedTitle && hasOverlappingType) {
      return 'Jadwal "$rawTitle" dengan jenis yang sama untuk "$assetName" sudah terjadwal pada hari tersebut.';
    }

    return null;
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
      final message = _conflictMessage(
        existing: data,
        scheduledAt: scheduledAt,
        normalizedTitle: normalizedTitle,
        rawTitle: title,
        newTypesLower: newTypesLower,
        assetName: assetName,
      );
      if (message != null) {
        throw DuplicateScheduleException(message);
      }
    }
  }

  /// Memvalidasi lalu memasang/memindahkan dokumen slot unik di dalam
  /// [transaction]. Semua pembacaan dilakukan sebelum penulisan sesuai aturan
  /// transaksi Firestore.
  Future<void> _reserveSlots({
    required Transaction transaction,
    required String scheduleId,
    required String assetId,
    required String assetName,
    required String title,
    required DateTime scheduledAt,
    required List<String> maintenanceTypes,
    required List<String> newSlotIds,
    required Set<String> previousSlotIds,
  }) async {
    final normalizedTitle = title.trim().toLowerCase();
    final newTypesLower =
        maintenanceTypes.map((e) => e.trim().toLowerCase()).toSet();

    final slotSnapshots = <String, DocumentSnapshot<Object?>>{};
    for (final slotId in newSlotIds) {
      slotSnapshots[slotId] = await transaction.get(_slotsRef.doc(slotId));
    }

    final ownerSnapshots = <String, DocumentSnapshot<Object?>>{};
    final staleSlotIds = <String>[];
    String? conflictMessage;

    for (final entry in slotSnapshots.entries) {
      final snap = entry.value;
      if (!snap.exists) continue;

      final data = snap.data() as Map<String, dynamic>? ?? {};
      final ownerId = (data['scheduleId'] ?? '').toString();
      if (ownerId.isEmpty || ownerId == scheduleId) continue;

      var ownerSnap = ownerSnapshots[ownerId];
      if (ownerSnap == null) {
        ownerSnap = await transaction.get(_schedulesRef.doc(ownerId));
        ownerSnapshots[ownerId] = ownerSnap;
      }

      final ownerData = ownerSnap.data() as Map<String, dynamic>? ?? {};
      if (!ownerSnap.exists || !_isPendingStatus(ownerData)) {
        staleSlotIds.add(entry.key);
        continue;
      }

      final message = _conflictMessage(
        existing: ownerData,
        scheduledAt: scheduledAt,
        normalizedTitle: normalizedTitle,
        rawTitle: title,
        newTypesLower: newTypesLower,
        assetName: assetName,
      );

      if (message != null) {
        conflictMessage ??= message;
      } else {
        // Slot tidak lagi cocok dengan jadwal pemiliknya (mis. sudah diedit).
        staleSlotIds.add(entry.key);
      }
    }

    if (conflictMessage != null) {
      throw DuplicateScheduleException(conflictMessage);
    }

    for (final slotId in staleSlotIds) {
      transaction.delete(_slotsRef.doc(slotId));
    }

    final newSlotIdSet = newSlotIds.toSet();
    for (final slotId in previousSlotIds) {
      if (!newSlotIdSet.contains(slotId)) {
        transaction.delete(_slotsRef.doc(slotId));
      }
    }

    for (final slotId in newSlotIdSet) {
      transaction.set(_slotsRef.doc(slotId), {
        'scheduleId': scheduleId,
        'assetId': assetId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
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
    final cleanTypes = maintenanceTypes
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final formattedType = formatMaintenanceTypes(cleanTypes);
    final slotIds = _slotIdsFor(
      assetId: assetId,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: cleanTypes,
    );

    await _cekDuplikatJadwal(
      assetId: assetId,
      assetName: assetName,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: cleanTypes,
    );

    final docRef = _schedulesRef.doc();
    final payload = <String, dynamic>{
      'title': cleanTitle,
      'assetId': assetId,
      'assetName': assetName,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'maintenanceType': formattedType,
      'maintenanceTypes': cleanTypes,
      'estimatedCost': estimatedCost,
      'notes': notes.trim(),
      'status': 'pending',
      'slotIds': slotIds,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore.runTransaction((transaction) async {
      await _reserveSlots(
        transaction: transaction,
        scheduleId: docRef.id,
        assetId: assetId,
        assetName: assetName,
        title: cleanTitle,
        scheduledAt: scheduledAt,
        maintenanceTypes: cleanTypes,
        newSlotIds: slotIds,
        previousSlotIds: const <String>{},
      );
      transaction.set(docRef, payload);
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
    final cleanTypes = maintenanceTypes
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final formattedType = formatMaintenanceTypes(cleanTypes);
    final slotIds = _slotIdsFor(
      assetId: assetId,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: cleanTypes,
    );

    await _cekDuplikatJadwal(
      assetId: assetId,
      assetName: assetName,
      title: cleanTitle,
      scheduledAt: scheduledAt,
      maintenanceTypes: cleanTypes,
      excludeScheduleId: scheduleId,
    );

    final docRef = _schedulesRef.doc(scheduleId);

    await _firestore.runTransaction((transaction) async {
      final currentSnap = await transaction.get(docRef);
      if (!currentSnap.exists) {
        throw StateError('Jadwal tidak ditemukan atau sudah dihapus.');
      }

      final currentData = currentSnap.data() as Map<String, dynamic>? ?? {};
      if (!_isPendingStatus(currentData)) {
        throw StateError('Jadwal yang sudah selesai tidak dapat diubah.');
      }

      final previousSlotIds = _slotIdsFromData(currentData).toSet();

      await _reserveSlots(
        transaction: transaction,
        scheduleId: scheduleId,
        assetId: assetId,
        assetName: assetName,
        title: cleanTitle,
        scheduledAt: scheduledAt,
        maintenanceTypes: cleanTypes,
        newSlotIds: slotIds,
        previousSlotIds: previousSlotIds,
      );

      transaction.update(docRef, {
        'title': cleanTitle,
        'assetId': assetId,
        'assetName': assetName,
        'scheduledAt': Timestamp.fromDate(scheduledAt),
        'maintenanceType': formattedType,
        'maintenanceTypes': cleanTypes,
        'estimatedCost': estimatedCost,
        'notes': notes.trim(),
        'slotIds': slotIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    // scheduleMaintenanceReminder membatalkan pengingat lama lebih dulu lalu
    // menjadwalkan ulang sesuai tanggal/jam terbaru.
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
    final docRef = _schedulesRef.doc(scheduleId);

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (!snap.exists) return;

      final data = snap.data() as Map<String, dynamic>? ?? {};
      for (final slotId in _slotIdsFromData(data)) {
        transaction.delete(_slotsRef.doc(slotId));
      }
      transaction.delete(docRef);
    });

    await NotificationService.instance.cancelMaintenanceReminder(scheduleId);
  }

  // Tandai jadwal selesai, batalkan notifikasi, dan pindahkan ke riwayat perawatan aset
  Future<void> tandaiSelesai({
    required String scheduleId,
    required Map<String, dynamic> scheduleData,
  }) async {
    final scheduleDoc = _schedulesRef.doc(scheduleId);

    await _firestore.runTransaction<void>((transaction) async {
      final scheduleSnap = await transaction.get(scheduleDoc);
      if (!scheduleSnap.exists) {
        // Sudah dihapus: tidak ada yang perlu ditandai selesai.
        return;
      }

      final liveData = scheduleSnap.data() as Map<String, dynamic>? ?? {};
      // Utamakan data terbaru dari Firestore agar keputusan idempoten.
      final data = <String, dynamic>{...scheduleData, ...liveData};

      // Idempoten: jika sudah selesai, jangan buat riwayat baru lagi.
      if (!_isPendingStatus(data)) return;

      final String assetId = (data['assetId'] ?? '').toString();
      final num rawEstimate = (data['estimatedCost'] as num?) ?? 0;
      final double finalCost = rawEstimate.toDouble();
      final String notes = (data['notes'] ?? '').toString().trim();
      final String title = (data['title'] ?? '').toString();
      final String detailText = notes.isNotEmpty ? notes : title;
      final List<String> parsedTypes = parseMaintenanceTypes(data);
      final String formattedType = formatMaintenanceTypes(parsedTypes);

      // Semua pembacaan harus selesai sebelum penulisan transaksi.
      DocumentReference? assetRef;
      DocumentSnapshot<Object?>? assetSnap;
      if (assetId.isNotEmpty) {
        assetRef = _assetsRef.doc(assetId);
        assetSnap = await transaction.get(assetRef);
      }

      for (final slotId in _slotIdsFromData(data)) {
        transaction.delete(_slotsRef.doc(slotId));
      }

      transaction.update(scheduleDoc, {
        'status': 'completed',
        'isCompleted': true,
        'completedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (assetRef != null && assetSnap != null && assetSnap.exists) {
        // ID riwayat deterministik dari scheduleId mencegah duplikasi riwayat
        // walaupun metode ini terpanggil ulang.
        final maintenanceDoc = assetRef
            .collection('maintenance_history')
            .doc('schedule_$scheduleId');

        transaction.set(maintenanceDoc, {
          'userId': _uid,
          'scheduleId': scheduleId,
          'title': title,
          'assetId': assetId,
          'assetName': data['assetName'] ?? '',
          'maintenanceType': formattedType,
          'maintenanceTypes': parsedTypes,
          'cost': finalCost,
          'detail': detailText,
          'notes': notes,
          'completedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        transaction.update(assetRef, {
          'lastMaintenance': _formatTanggalIndo(DateTime.now()),
          'lastMaintenanceCost': _formatRupiah(finalCost),
          if (detailText.isNotEmpty) 'maintenanceDetail': detailText,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });

    // Selalu batalkan pengingat; aman dipanggil berulang kali.
    await NotificationService.instance.cancelMaintenanceReminder(scheduleId);
  }
}
