// ignore_for_file: depend_on_referenced_packages
//
// White-box tests for Keepora.
//
// Covers three areas that are otherwise untested:
//   1. Manual form validation (no Form/TextFormField.validator exists).
//   2. Hand-rolled thousand-separator formatting/parsing.
//   3. Maintenance-schedule status labels rendered by JadwalScreen,
//      NotifikasiScreen and HomeScreen.
//
// The production code has no dependency injection for Firebase: services bind
// FirebaseFirestore.instance / FirebaseAuth.instance in field initializers.
// To stay white-box without touching lib/, this file replaces the *platform*
// layer (FirebaseFirestorePlatform / FirebaseAuthPlatform) with in-memory
// fakes, which is exactly the seam cloud_firestore/cloud_firestore_platform_interface
// expose for plugin implementers. No lib/ file is modified.

import 'dart:async';

import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:Keepora/screens/detail_jadwal_screen.dart';
import 'package:Keepora/screens/edit_riwayat_screen.dart';
import 'package:Keepora/screens/home_screen.dart';
import 'package:Keepora/screens/jadwal_screen.dart';
import 'package:Keepora/screens/login_screen.dart';
import 'package:Keepora/screens/notifikasi_screen.dart';
import 'package:Keepora/screens/register_screen.dart';
import 'package:Keepora/screens/tambah_barang_screen.dart';
import 'package:Keepora/screens/tambah_jadwal_screen.dart';
import 'package:Keepora/services/asset_service.dart';
import 'package:Keepora/services/jadwal_service.dart';

const String _uid = 'user-whitebox';

// ---------------------------------------------------------------------------
// In-memory platform layer
// ---------------------------------------------------------------------------

class _FakeUser with MockPlatformInterfaceMixin implements UserPlatform {
  @override
  String get uid => _uid;

  @override
  String? get email => 'whitebox@example.com';

  @override
  String? get displayName => 'Whitebox Tester';

  @override
  bool get isEmailVerified => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthPlatform
    with MockPlatformInterfaceMixin
    implements FirebaseAuthPlatform {
  final _FakeUser user = _FakeUser();

  @override
  UserPlatform? get currentUser => user;

  @override
  Stream<UserPlatform?> userChanges() => Stream<UserPlatform?>.value(user);

  @override
  Stream<UserPlatform?> authStateChanges() => Stream<UserPlatform?>.value(user);

  @override
  Stream<UserPlatform?> idTokenChanges() => Stream<UserPlatform?>.value(user);

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) =>
      this;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

abstract class _FakeQueryBase
    with MockPlatformInterfaceMixin
    implements QueryPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

abstract class _FakeDocBase
    with MockPlatformInterfaceMixin
    implements DocumentReferencePlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Minimal in-memory Firestore. [docs] maps a full document path
/// (`users/<uid>/schedules/<id>`) to its data.
class _FakeFirestorePlatform
    with MockPlatformInterfaceMixin
    implements FirebaseFirestorePlatform {
  final Map<String, Map<String, dynamic>> docs =
      <String, Map<String, dynamic>>{};

  /// Values written through `update`/`set`, keyed by document path.
  final Map<String, Map<String, dynamic>> writes =
      <String, Map<String, dynamic>>{};

  @override
  FirebaseFirestorePlatform delegateFor({
    required FirebaseApp app,
    required String databaseId,
  }) =>
      this;

  @override
  FirebaseApp get app => Firebase.app();

  @override
  String get databaseId => '(default)';

  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _FakeCollection(this, _trimSlashes(collectionPath));

  @override
  DocumentReferencePlatform doc(String documentPath) =>
      _FakeDocRef(this, _trimSlashes(documentPath));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _trimSlashes(String path) {
  var result = path;
  while (result.startsWith('/')) {
    result = result.substring(1);
  }
  while (result.endsWith('/')) {
    result = result.substring(0, result.length - 1);
  }
  return result;
}

class _FakeCollection extends _FakeQueryBase
    implements CollectionReferencePlatform {
  _FakeCollection(this.firestore, this.path);

  @override
  final _FakeFirestorePlatform firestore;
  @override
  final String path;

  @override
  String get id => path.split('/').last;

  @override
  DocumentReferencePlatform? get parent {
    final parts = path.split('/');
    if (parts.length < 2) return null;
    return _FakeDocRef(firestore, parts.sublist(0, parts.length - 1).join('/'));
  }

  @override
  Map<String, dynamic> get parameters => _emptyParameters;

  @override
  DocumentReferencePlatform doc([String? documentId]) =>
      _FakeDocRef(firestore, '$path/${documentId ?? 'auto'}');

  @override
  QueryPlatform where(List<List<dynamic>> conditions) =>
      _FakeQuery(firestore, path, conditions: conditions);

  @override
  QueryPlatform orderBy(Object field, {bool descending = false}) =>
      _FakeQuery(firestore, path, orderField: field, descending: descending);

  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) =>
      Stream<QuerySnapshotPlatform>.value(
        _FakeQuery(firestore, path).build(),
      );

  @override
  Future<QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async =>
      _FakeQuery(firestore, path).build();
}

class _FakeQuery extends _FakeQueryBase {
  _FakeQuery(
    this.firestore,
    this.collectionPath, {
    this.conditions = const <List<dynamic>>[],
    this.orderField,
    this.descending = false,
  });

  @override
  final _FakeFirestorePlatform firestore;
  final String collectionPath;
  final List<List<dynamic>> conditions;
  final Object? orderField;
  final bool descending;

  @override
  Map<String, dynamic> get parameters => _emptyParameters;

  @override
  bool get isCollectionGroupQuery => false;

  @override
  QueryPlatform where(List<List<dynamic>> newConditions) => _FakeQuery(
        firestore,
        collectionPath,
        conditions: <List<dynamic>>[...conditions, ...newConditions],
        orderField: orderField,
        descending: descending,
      );

  @override
  QueryPlatform orderBy(Object field, {bool descending = false}) => _FakeQuery(
        firestore,
        collectionPath,
        conditions: conditions,
        orderField: field,
        descending: descending,
      );

  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) =>
      Stream<QuerySnapshotPlatform>.value(build());

  @override
  Future<QuerySnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async =>
      build();

  QuerySnapshotPlatform build() {
    final prefix = '$collectionPath/';
    final matches = <MapEntry<String, Map<String, dynamic>>>[];

    for (final entry in firestore.docs.entries) {
      if (!entry.key.startsWith(prefix)) continue;
      final rest = entry.key.substring(prefix.length);
      if (rest.isEmpty || rest.contains('/')) continue;
      if (!_matches(entry.key, entry.value)) continue;
      matches.add(entry);
    }

    final field = _fieldName(orderField);
    if (field != null) {
      matches.sort((a, b) {
        final comparison = _compareValues(a.value[field], b.value[field]);
        return descending ? -comparison : comparison;
      });
    }

    final snapshots = <DocumentSnapshotPlatform>[
      for (final entry in matches)
        DocumentSnapshotPlatform(
          firestore,
          entry.key,
          entry.value,
          PigeonSnapshotMetadata(hasPendingWrites: false, isFromCache: false),
        ),
    ];

    return QuerySnapshotPlatform(
      snapshots,
      <DocumentChangePlatform>[
        for (var i = 0; i < snapshots.length; i++)
          DocumentChangePlatform(DocumentChangeType.added, -1, i, snapshots[i]),
      ],
      SnapshotMetadataPlatform(false, false),
    );
  }

  bool _matches(String documentPath, Map<String, dynamic> data) {
    for (final condition in conditions) {
      final field = condition[0];
      final operator = condition[1] as String;
      final value = condition[2];

      dynamic actual;
      if (field == FieldPath.documentId) {
        actual = documentPath.split('/').last;
      } else if (field is FieldPath) {
        actual = data[field.components.join('.')];
      } else {
        actual = data[field.toString()];
      }

      switch (operator) {
        case '==':
          if (actual != value) return false;
        case '!=':
          if (actual == value) return false;
        case 'array-contains':
          if (actual is! Iterable || !actual.any((v) => v == value)) {
            return false;
          }
        default:
          return false;
      }
    }
    return true;
  }
}

const Map<String, dynamic> _emptyParameters = <String, dynamic>{
  'where': <List<dynamic>>[],
  'orderBy': <List<dynamic>>[],
};

String? _fieldName(Object? field) {
  if (field is FieldPath) return field.components.join('.');
  if (field is String) return field;
  return null;
}

int _compareValues(dynamic a, dynamic b) {
  if (a is Timestamp && b is Timestamp) return a.compareTo(b);
  if (a is Comparable && b != null) {
    try {
      return a.compareTo(b);
    } catch (_) {
      return 0;
    }
  }
  return 0;
}

class _FakeDocRef extends _FakeDocBase implements DocumentReferencePlatform {
  _FakeDocRef(this.firestore, this.path);

  @override
  final _FakeFirestorePlatform firestore;
  @override
  final String path;

  @override
  String get id => path.split('/').last;

  @override
  CollectionReferencePlatform get parent {
    final parts = path.split('/');
    return _FakeCollection(firestore, parts.sublist(0, parts.length - 1).join('/'));
  }

  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _FakeCollection(firestore, '$path/${_trimSlashes(collectionPath)}');

  @override
  Future<DocumentSnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) async {
    final data = firestore.docs[path];
    return DocumentSnapshotPlatform(
      firestore,
      path,
      data,
      PigeonSnapshotMetadata(hasPendingWrites: false, isFromCache: false),
    );
  }

  @override
  Future<void> update(Map<FieldPath, dynamic> data) async {
    final target =
        firestore.writes.putIfAbsent(path, () => <String, dynamic>{});
    target.addAll(<String, dynamic>{
      for (final entry in data.entries)
        entry.key.components.join('.'): entry.value,
    });
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    firestore.writes[path] = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> delete() async {
    firestore.docs.remove(path);
  }
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

late _FakeAuthPlatform _auth;
late _FakeFirestorePlatform _firestore;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();

    _auth = _FakeAuthPlatform();
    _firestore = _FakeFirestorePlatform();

    // These are the same seams plugin implementations use; setting them before
    // any screen builds keeps asset/jadwal services free of native channels.
    FirebaseAuthPlatform.instance = _auth;
    FirebaseFirestorePlatform.instance = _firestore;
  });

  setUp(() {
    _firestore.docs.clear();
    _firestore.writes.clear();
  });

  // -------------------------------------------------------------------------
  // 1. Form validation
  // -------------------------------------------------------------------------

  group('Validasi form TambahBarangScreen', () {
    testWidgets('submit kosong menampilkan enam pesan validasi', (tester) async {
      await _pumpScreen(tester, const TambahBarangScreen());

      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Barang'));
      await tester.pump();

      expect(find.text('Nama barang wajib diisi'), findsOneWidget);
      expect(find.text('Kategori barang wajib dipilih'), findsOneWidget);
      // The same date error is rendered for both purchase-date fields.
      expect(find.text('Tanggal pembelian wajib dipilih'), findsWidgets);
      expect(find.text('Wajib diisi'), findsOneWidget);
      expect(find.text('Kondisi barang wajib dipilih'), findsOneWidget);
      expect(find.text('Rincian kondisi barang wajib diisi'), findsOneWidget);
    });

    testWidgets('harga 999 ditolak, 1000 dan 0 diterima', (tester) async {
      await _pumpScreen(tester, const TambahBarangScreen());
      final priceField = find.byType(TextField).at(1);

      await tester.enterText(priceField, '999');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Barang'));
      await tester.pump();
      expect(find.text('Min. Rp 1.000 / 0'), findsOneWidget);

      await tester.enterText(priceField, '1000');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Barang'));
      await tester.pump();
      expect(find.text('Min. Rp 1.000 / 0'), findsNothing);
      expect(find.text('Wajib diisi'), findsNothing);

      await tester.enterText(priceField, '0');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Barang'));
      await tester.pump();
      expect(find.text('Min. Rp 1.000 / 0'), findsNothing);
      expect(find.text('Wajib diisi'), findsNothing);
    });
  });

  group('Validasi form TambahJadwalScreen', () {
    testWidgets('submit kosong menampilkan enam pesan validasi', (tester) async {
      await _pumpScreen(tester, const TambahJadwalScreen());

      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Jadwal'));
      await tester.pump();

      expect(find.text('Nama jadwal wajib diisi'), findsOneWidget);
      expect(find.text('Nama barang wajib dipilih'), findsOneWidget);
      expect(find.text('Tanggal wajib dipilih'), findsOneWidget);
      expect(find.text('Jam wajib dipilih'), findsOneWidget);
      expect(
        find.text('Jenis perawatan wajib dipilih minimal 1'),
        findsOneWidget,
      );
      expect(find.text('Estimasi biaya wajib diisi'), findsOneWidget);
    });

    testWidgets('biaya 1..999 ditolak, biaya 0 diterima', (tester) async {
      await _pumpScreen(tester, const TambahJadwalScreen());
      final costField = find.byType(TextField).at(1);

      await tester.enterText(costField, '999');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Jadwal'));
      await tester.pump();
      expect(
        find.text('Estimasi biaya minimal Rp 1.000 (atau Rp 0)'),
        findsOneWidget,
      );

      await tester.enterText(costField, '0');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Jadwal'));
      await tester.pump();
      expect(
        find.text('Estimasi biaya minimal Rp 1.000 (atau Rp 0)'),
        findsNothing,
      );
      expect(find.text('Estimasi biaya wajib diisi'), findsNothing);
    });
  });

  group('Validasi form EditRiwayatScreen', () {
    testWidgets('nama jadwal kosong menampilkan top notif', (tester) async {
      await _pumpScreen(tester, _editRiwayatScreen());

      await tester.enterText(find.byType(TextField).at(0), '');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pump();

      expect(find.text('Nama jadwal wajib diisi.'), findsOneWidget);
      await _drainTopNotif(tester);
    });

    testWidgets('biaya 1..999 ditolak', (tester) async {
      await _pumpScreen(tester, _editRiwayatScreen());

      await tester.enterText(find.byType(TextField).at(1), '999');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pump();

      expect(
        find.text(
          'Biaya perawatan minimal Rp 1.000 (atau isi Rp 0 jika tanpa biaya).',
        ),
        findsOneWidget,
      );
      await _drainTopNotif(tester);
    });

    testWidgets('biaya 0 diterima dan update dikirim ke service', (tester) async {
      await _pumpScreen(tester, _editRiwayatScreen());

      await tester.enterText(find.byType(TextField).at(1), '0');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.text(
          'Biaya perawatan minimal Rp 1.000 (atau isi Rp 0 jika tanpa biaya).',
        ),
        findsNothing,
      );
      expect(
        _firestore.writes.keys.any(
          (path) => path.endsWith('/maintenance_history/riwayat-1'),
        ),
        isTrue,
      );
      expect(
        _firestore.writes['users/$_uid/assets/barang-1/maintenance_history/riwayat-1']
            ?['cost'],
        0,
      );

      await _drainTopNotif(tester);
    });
  });

  group('Validasi form autentikasi', () {
    testWidgets('LoginScreen menolak field kosong', (tester) async {
      await _pumpScreen(tester, const LoginScreen());

      await tester.tap(find.text('Masuk'));
      await tester.pump();

      expect(
        find.text('Silakan isi email dan password Anda.'),
        findsOneWidget,
      );
      await _drainTopNotif(tester);
    });

    testWidgets('LoginScreen menandai email tidak valid', (tester) async {
      await _pumpScreen(tester, const LoginScreen());

      await tester.enterText(find.byType(TextField).at(0), 'bukan-email');
      await tester.enterText(find.byType(TextField).at(1), 'abc123');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text('Masuk'));
      await tester.pump();

      expect(find.text('Masukkan alamat email yang valid'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('RegisterScreen menolak password kurang dari 6 karakter',
        (tester) async {
      await _pumpScreen(tester, const RegisterScreen());

      await tester.enterText(find.byType(TextField).at(0), 'baru@example.com');
      await tester.enterText(find.byType(TextField).at(1), '12345');
      await tester.enterText(find.byType(TextField).at(2), '12345');
      await tester.pump(const Duration(milliseconds: 900));

      await tester.tap(find.text('Daftar'));
      await tester.pump();

      expect(
        find.text(
          'Password harus 6–8 karakter dengan kombinasi huruf dan angka.',
        ),
        findsOneWidget,
      );
      await _drainTopNotif(tester);
    });

    testWidgets('RegisterScreen menolak password tanpa angka', (tester) async {
      await _pumpScreen(tester, const RegisterScreen());

      await tester.enterText(find.byType(TextField).at(0), 'baru@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'abcdef');
      await tester.enterText(find.byType(TextField).at(2), 'abcdef');
      await tester.pump(const Duration(milliseconds: 900));

      await tester.tap(find.text('Daftar'));
      await tester.pump();

      expect(
        find.text(
          'Password harus 6–8 karakter dengan kombinasi huruf dan angka.',
        ),
        findsOneWidget,
      );
      await _drainTopNotif(tester);
    });

    testWidgets('RegisterScreen menerima 6 karakter huruf+angka, lalu cek konfirmasi',
        (tester) async {
      await _pumpScreen(tester, const RegisterScreen());

      await tester.enterText(find.byType(TextField).at(0), 'baru@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'abcde1');
      await tester.enterText(find.byType(TextField).at(2), 'abcde2');
      await tester.pump(const Duration(milliseconds: 900));

      await tester.tap(find.text('Daftar'));
      await tester.pump();

      // If the password rule had rejected 'abcde1', this mismatch message
      // would never be reached.
      expect(
        find.text('Konfirmasi password tidak cocok dengan password Anda.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Password harus 6–8 karakter dengan kombinasi huruf dan angka.',
        ),
        findsNothing,
      );
      await _drainTopNotif(tester);
    });
  });

  // -------------------------------------------------------------------------
  // 2. Thousand-separator formatting
  // -------------------------------------------------------------------------

  group('Format ribuan', () {
    testWidgets('TambahBarang: 1000 menjadi 1.000', (tester) async {
      await _pumpScreen(tester, const TambahBarangScreen());
      final priceField = find.byType(TextField).at(1);

      await tester.enterText(priceField, '1000');
      await tester.pump();

      expect(_textOf(tester, priceField), '1.000');
    });

    testWidgets('TambahBarang: "Rp 2500000" menjadi 2.500.000', (tester) async {
      await _pumpScreen(tester, const TambahBarangScreen());
      final priceField = find.byType(TextField).at(1);

      await tester.enterText(priceField, 'Rp 2500000');
      await tester.pump();

      expect(_textOf(tester, priceField), '2.500.000');
    });

    testWidgets('TambahBarang: 0001 tampil 0.001 tetapi tetap di bawah minimum',
        (tester) async {
      await _pumpScreen(tester, const TambahBarangScreen());
      final priceField = find.byType(TextField).at(1);

      await tester.enterText(priceField, '0001');
      await tester.pump();
      expect(_textOf(tester, priceField), '0.001');

      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Barang'));
      await tester.pump();
      expect(find.text('Min. Rp 1.000 / 0'), findsOneWidget);
    });

    testWidgets('TambahJadwal: onChanged mengubah 1500000 menjadi 1.500.000',
        (tester) async {
      await _pumpScreen(tester, const TambahJadwalScreen());
      final costField = find.byType(TextField).at(1);

      await tester.enterText(costField, '1500000');
      await tester.pump();

      expect(_textOf(tester, costField), '1.500.000');
    });

    testWidgets('EditRiwayat: formatter memangkas 0001 menjadi 1',
        (tester) async {
      await _pumpScreen(tester, _editRiwayatScreen());
      final costField = find.byType(TextField).at(1);

      await tester.enterText(costField, '0001');
      await tester.pump();

      expect(_textOf(tester, costField), '1');
    });

    testWidgets('DetailJadwal: biaya dibulatkan saat ditampilkan', (tester) async {
      await _pumpScreen(
        tester,
        DetailJadwalScreen(
          scheduleId: 'jadwal-1',
          data: _scheduleData(
            estimatedCost: 150000.6,
            scheduledAt: _daysFromToday(2),
          ),
        ),
      );
      expect(find.text('Rp 150.001'), findsOneWidget);

      await _pumpScreen(
        tester,
        DetailJadwalScreen(
          key: const ValueKey<String>('detail-kedua'),
          scheduleId: 'jadwal-2',
          data: _scheduleData(
            estimatedCost: 150000,
            scheduledAt: _daysFromToday(2),
          ),
        ),
        resetSurface: false,
      );
      expect(find.text('Rp 150.000'), findsOneWidget);
    });

    testWidgets('EditJadwal: estimatedCost 0 membuat field biaya kosong',
        (tester) async {
      await _pumpScreen(
        tester,
        EditJadwalScreen(
          scheduleId: 'jadwal-1',
          data: _scheduleData(
            estimatedCost: 0,
            scheduledAt: _daysFromToday(2),
          ),
          jadwalService: JadwalService(),
        ),
      );

      final costField = find.byType(TextField).at(1);
      expect(_textOf(tester, costField), '');
    });

    testWidgets('EditJadwal: estimatedCost 1500000 tampil 1.500.000',
        (tester) async {
      await _pumpScreen(
        tester,
        EditJadwalScreen(
          scheduleId: 'jadwal-1',
          data: _scheduleData(
            estimatedCost: 1500000,
            scheduledAt: _daysFromToday(2),
          ),
          jadwalService: JadwalService(),
        ),
      );

      final costField = find.byType(TextField).at(1);
      expect(_textOf(tester, costField), '1.500.000');
    });
  });

  // -------------------------------------------------------------------------
  // 3. Schedule status labels
  // -------------------------------------------------------------------------

  group('Label status jadwal - NotifikasiScreen', () {
    testWidgets('menampilkan empat status relatif dan pesan kontekstual',
        (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'notif-kemarin': _scheduleData(
          title: 'Servis Kemarin',
          assetName: 'AC Kamar',
          type: 'Perbaikan',
          scheduledAt: _daysFromToday(-1),
        ),
        'notif-hari-ini': _scheduleData(
          title: 'Servis Hari Ini',
          assetName: 'Motor',
          type: 'Perawatan',
          scheduledAt: _daysFromToday(0),
        ),
        'notif-besok': _scheduleData(
          title: 'Servis Besok',
          assetName: 'Laptop',
          type: 'Penggantian Komponen',
          scheduledAt: _daysFromToday(1),
        ),
        'notif-dua-hari': _scheduleData(
          title: 'Servis Dua Hari',
          assetName: 'Kulkas',
          type: 'Pembersihan',
          scheduledAt: _daysFromToday(2),
        ),
      });

      await _pumpScreen(tester, const NotifikasiScreen());

      expect(find.text('Terlewat 1 Hari'), findsOneWidget);
      expect(find.text('Hari Ini'), findsOneWidget);
      expect(find.text('Besok'), findsOneWidget);
      expect(find.text('2 Hari Lagi'), findsOneWidget);

      expect(
        find.text('Perbaikan untuk barang AC Kamar telah melewati tenggat'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Siapkan biaya penggantian komponen untuk barang Laptop',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Jadwal pembersihan untuk barang Kulkas dijadwalkan'),
        findsOneWidget,
      );
    });

    testWidgets('hanya menampilkan jadwal berstatus pending', (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'selesai': <String, dynamic>{
          ..._scheduleData(
            title: 'Sudah Selesai',
            scheduledAt: _daysFromToday(1),
          ),
          'status': 'completed',
        },
        'pending': _scheduleData(
          title: 'Masih Pending',
          scheduledAt: _daysFromToday(1),
        ),
      });

      await _pumpScreen(tester, const NotifikasiScreen());

      expect(find.text('Masih Pending'), findsOneWidget);
      expect(find.text('Sudah Selesai'), findsNothing);
    });
  });

  group('Label status jadwal - JadwalScreen', () {
    testWidgets('menampilkan countdown terlewat, hari ini, dan n hari',
        (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'kemarin': _scheduleData(
          title: 'Kemarin',
          scheduledAt: _daysFromToday(-1),
        ),
        'hari-ini': _scheduleData(
          title: 'Hari Ini',
          scheduledAt: _daysFromToday(0),
        ),
        'tiga-hari': _scheduleData(
          title: 'Tiga Hari',
          scheduledAt: _daysFromToday(3),
        ),
      });

      await _pumpScreen(tester, const JadwalScreen());

      expect(find.text('Terlewat / 09.30 WIB'), findsOneWidget);
      expect(find.text('Hari ini / 09.30 WIB'), findsOneWidget);
      expect(find.text('3 Hari / 09.30 WIB'), findsOneWidget);
    });

    testWidgets('warna badge mengikuti ambang 3/15 hari', (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'merah': _scheduleData(
          title: 'Merah',
          scheduledAt: _daysFromToday(3),
        ),
        'kuning': _scheduleData(
          title: 'Kuning',
          scheduledAt: _daysFromToday(10),
        ),
        'hijau': _scheduleData(
          title: 'Hijau',
          scheduledAt: _daysFromToday(20),
        ),
      });

      await _pumpScreen(tester, const JadwalScreen());

      expect(_colorOf(tester, '3 Hari / 09.30 WIB'), const Color(0xFFDC2626));
      expect(_colorOf(tester, '10 Hari / 09.30 WIB'), const Color(0xFFD97706));
      expect(_colorOf(tester, '20 Hari / 09.30 WIB'), const Color(0xFF15803D));
    });
  });

  group('Label status jadwal - HomeScreen', () {
    testWidgets('menampilkan label Besok untuk jadwal terdekat', (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'besok': _scheduleData(
          title: 'Servis Besok',
          assetName: 'Laptop',
          scheduledAt: _daysFromToday(1),
        ),
      });

      await _pumpScreen(tester, const HomeScreen());
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Servis Besok'), findsOneWidget);
      expect(find.text('Besok'), findsOneWidget);
    });

    testWidgets('mengabaikan jadwal selesai dan menampilkan label Hari Ini',
        (tester) async {
      _seedSchedules(<String, Map<String, dynamic>>{
        'selesai': <String, dynamic>{
          ..._scheduleData(
            title: 'Sudah Selesai',
            scheduledAt: _daysFromToday(1),
          ),
          'status': 'completed',
        },
        'hari-ini': _scheduleData(
          title: 'Servis Hari Ini',
          scheduledAt: _daysFromToday(0),
        ),
      });

      await _pumpScreen(tester, const HomeScreen());
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Servis Hari Ini'), findsOneWidget);
      expect(find.text('Hari Ini'), findsOneWidget);
      expect(find.text('Sudah Selesai'), findsNothing);
    });
  });
}

// ---------------------------------------------------------------------------
// Test helpers
// ---------------------------------------------------------------------------

DateTime _daysFromToday(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 9, 30)
      .add(Duration(days: offset));
}

Map<String, dynamic> _scheduleData({
  String title = 'Perawatan Barang',
  String assetName = 'Laptop',
  String type = 'Perawatan',
  DateTime? scheduledAt,
  double estimatedCost = 150000,
  String status = 'pending',
}) {
  return <String, dynamic>{
    'title': title,
    'assetId': 'barang-1',
    'assetName': assetName,
    'scheduledAt': Timestamp.fromDate(scheduledAt ?? _daysFromToday(2)),
    'maintenanceType': type,
    'maintenanceTypes': <String>[type],
    'estimatedCost': estimatedCost,
    'notes': 'Catatan',
    'status': status,
  };
}

void _seedSchedules(Map<String, Map<String, dynamic>> schedules) {
  for (final entry in schedules.entries) {
    _firestore.docs['users/$_uid/schedules/${entry.key}'] = entry.value;
  }
}

EditRiwayatScreen _editRiwayatScreen() {
  return EditRiwayatScreen(
    assetId: 'barang-1',
    historyId: 'riwayat-1',
    data: <String, dynamic>{
      'title': 'Servis Rutin',
      'assetName': 'Laptop',
      'maintenanceType': 'Perawatan',
      'cost': 50000,
      'detail': 'Catatan servis',
      'completedAt': Timestamp.fromDate(
        DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
          10,
          0,
        ),
      ),
    },
    assetService: AssetService(),
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  bool resetSurface = true,
}) async {
  if (resetSurface) {
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

String _textOf(WidgetTester tester, Finder field) {
  final widget = tester.widget<TextField>(field);
  return widget.controller!.text;
}

Color? _colorOf(WidgetTester tester, String text) {
  return tester.widget<Text>(find.text(text)).style?.color;
}

Future<void> _drainTopNotif(WidgetTester tester) async {
  // showTopNotif uses a 3 s timer plus a 220 ms dismissal animation.
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 300));
}
