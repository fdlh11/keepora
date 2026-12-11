# AGENTS.md

Keepora: Flutter app (Indonesian UI) for recording personal asset purchase/maintenance. Firebase Auth + Cloud Firestore. Android is the only configured Firebase target.

## Commands

```bash
flutter pub get
flutter analyze                 # baseline: 0 errors, 14 info (pre-existing; don't chase)
flutter test                    # runs test/keepora_whitebox_test.dart (26 tests, all pass)
flutter test test/path/file_test.dart -r expanded
flutter test test/path/file_test.dart --plain-name "case name"
flutter run -d <android-device>
```

- Do not try `flutter run -d chrome|linux|macos|windows|ios`: `lib/firebase_options.dart` only defines Android and throws `UnsupportedError` elsewhere.
- Imports use `package:Keepora/...` (capital K); the `package_names` analyzer info is expected.
- No CI, no formatter config, no state-management/router packages. Don't introduce Riverpod/Bloc/go_router just to make tests easier.

## Wiring

- `lib/main.dart`: Firebase + notification init, `appThemeNotifier`, named routes (`/`, `/login`, `/home`, `/notifikasi`, ...), `appNavigatorKey`.
- `lib/screens/*_screen.dart`: one screen per file, `State`/`setState` + `StreamBuilder`; services are constructed inside state classes (no DI).
- `lib/services/`: `asset_service.dart` (assets, maintenance history, legacy schedule CRUD), `jadwal_service.dart` (live schedule CRUD, duplicate checks, notifications), `auth_service.dart`, `otp_service.dart`, `notification_service.dart` (singleton), `theme_controller.dart` (dead code).
- Firestore paths: `users/{uid}/assets`, `users/{uid}/assets/{assetId}/maintenance_history`, `users/{uid}/schedules`, top-level `password_resets/{email}`.
- Cost data is stored in three shapes: asset `purchasePrice`/`lastMaintenanceCost` are formatted strings (`"Rp 1.000"`); `schedules.estimatedCost` is `double`; `maintenance_history.cost` is `String` (add), `int` (edit), or `double` (schedule completion). Every reader strips non-digits.

## Non-obvious constraints

- **Tests must not modify `lib/`** when the task says so. Production services capture static singletons in field initializers (`FirebaseFirestore.instance`/`FirebaseAuth.instance` at `asset_service.dart:18-19`, `jadwal_service.dart:14-15`, `otp_service.dart:7`).
- `fake_cloud_firestore` implements `FirebaseFirestore`, not `FirebaseFirestorePlatform`, so it **cannot** replace the app's `FirebaseFirestore.instance`. There is no injection point for Asset/OTP/Auth services; only `EditJadwalScreen` (`detail_jadwal_screen.dart:876-881`) and `EditRiwayatScreen` (`edit_riwayat_screen.dart:16-21`) accept a service object.
- Widget tests still work without native Firebase: add `firebase_core_platform_interface` as a dev dependency, then call `setupFirebaseCoreMocks()` and `await Firebase.initializeApp()` (no options) before pumping. Verified with `TambahBarangScreen`, `JadwalScreen`, `NotifikasiScreen`, `DetailJadwalScreen`. Without this, screen construction fails on `[core/no-app]`.
- There are **no `Form`/`TextFormField.validator` callbacks**. Validation is manual in `_validateForm()` / `_handle*()`; errors are private state fields rendered as red text, or `showTopNotif` overlays. Tests must tap submit and assert rendered text; there is no `FormField.errorText`.
- Currency formatting is hand-rolled (despite the unused `intl` dependency), duplicated ~8 times: `_formatRupiah(int|num)` → `"Rp 1.000"`; `_formatRibuan(String|int)` → `"1.000"`; `_RibuanFormatter` (`tambah_barang_screen.dart:1510`) / `_RibuanInputFormatter` (`edit_riwayat_screen.dart:675`) group digits and force the caret to the end. Parsing always strips `[^0-9]`, so `"Rp 1.500,50"` becomes `150050` and negative signs are lost. Pin current behavior in tests; flag bugs separately.
- Month-name tables use two conventions: leading `''` and `[date.month]` (jadwal/detail_jadwal/riwayat/notifikasi/services) vs 12 entries and `[date.month - 1]` (tambah_barang/detail_barang). Copy the file's convention; mixing them shifts Jan/Dec.
- Schedule status is duplicated, not a shared helper. Only `status: 'pending'` is shown by `JadwalService.streamJadwalAktif`; `HomeScreen` also treats `isCompleted == true` or `status: selesai/completed` as done. Labels differ: `'Terlambat N Hari'` (home, `home_screen.dart:224`), `'Terlewat / HH.mm WIB'` (jadwal, `jadwal_screen.dart:123`), `'Terlewat N Hari'` (notifikasi, `notifikasi_screen.dart:40`). Home's overdue check uses the full timestamp; countdowns use calendar-day differences.
- `DateTime.now()` is called directly; no clock injection and `fake_async` cannot change it. Build test dates relative to the current clock (today ± N), not fixed dates.
- Legacy `AssetService.addSchedule`/`completeSchedule`/`getSchedulesStream`/`deleteSchedule` write `isCompleted` without `status` and are unused by current screens. Don't use them as the reference behavior.
- Images are base64 data URIs stored in Firestore (`AssetService.uploadAssetImage`), not Firebase Storage; `firebase_storage` is unused, and `deleteAssetImageByUrl` is a no-op.
- `lib/services/theme_controller.dart` is dead code (key `app_theme_mode`, no references). The live theme is `appThemeNotifier`/`setAppTheme` in `lib/main.dart` (key `keepora_theme_mode`) used by `akun_screen.dart`.
- Password rules differ per screen: register requires 6–8 chars with letter + digit and caps input at 8 (`register_screen.dart:124-129`, `:588`); change-password requires min 6, no max (`ubah_password_screen.dart:166-171`); password-baru requires min 6, no max (`password_baru_screen.dart:35-40`). Strength indicators use yet another threshold. Test each screen's rule.
- UI copy is Indonesian and asserted exactly, including punctuation (`'Min. Rp 1.000 / 0'`, `'Minimal tanggal besok'`, en dash in `'6–8 karakter'`). Do not translate.
- Test timers: `showTopNotif` auto-dismisses after 3 s (pump it out or the test fails with a pending timer); splash 2.8 s; email validation debounce 800 ms; OTP 500–550 ms; process dialog 650/1300 ms. Looping/shimmer/Lottie animations make `pumpAndSettle()` hang — use bounded `pump(Duration)`.
- Set `GoogleFonts.config.allowRuntimeFetching = false` in tests; fonts are otherwise fetched at runtime.
- `tester.enterText` does apply `inputFormatters` (verified), so formatter behavior is testable through the price fields.

## White-box test plan (without changing `lib/`)

Goal: cover form validation, thousand formatting, schedule status, and service logic. Add files only under `test/` and `integration_test/`.

### Tier 1 — fast widget/unit tests (no emulator)

Add `firebase_core_platform_interface` (test helper) as a dev dependency, then use this harness:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    setupFirebaseCoreMocks();
    await Firebase.initializeApp(); // mock core supplies the default app
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
}
```

Suggested layout:

```text
test/helpers/firebase.dart              # harness above
test/helpers/finders.dart               # nthTextField, submit, top-notif assert/drain
test/screens/auth_validation_test.dart
test/screens/asset_form_validation_test.dart   # tambah_barang + detail_barang
test/screens/jadwal_form_validation_test.dart  # tambah_jadwal + edit_jadwal
test/screens/riwayat_form_validation_test.dart
test/screens/thousand_format_test.dart
test/services/jadwal_static_logic_test.dart
test/services/notification_service_test.dart
test/theme_test.dart
integration_test/services/asset_service_test.dart
integration_test/services/jadwal_service_test.dart
integration_test/screens/schedule_status_test.dart
```

### Form-validation matrix

| Target | Trigger / input | Expected |
| --- | --- | --- |
| `TambahBarangScreen` | submit empty | six messages: name, category, purchase date, price `'Wajib diisi'`, condition, condition detail (`tambah_barang_screen.dart:173-227`) |
| `TambahBarangScreen` | price `999` / `1000` / `0` | `'Min. Rp 1.000 / 0'` / valid / valid |
| `DetailBarangScreen` edit | submit empty | name, date, price errors; condition detail required only when condition != `'Bagus'` (`detail_barang_screen.dart:218-259`) |
| `TambahJadwalScreen` | submit empty | title, asset, date, time, type, cost errors (`tambah_jadwal_screen.dart:81-143`) |
| `TambahJadwalScreen` | cost `0` / `999` | valid / `'Estimasi biaya minimal Rp 1.000 (atau Rp 0)'` |
| `EditJadwalScreen` | empty cost / cost `999` | empty is valid (unlike add) / min-cost error (`detail_jadwal_screen.dart:947-996`) |
| `EditJadwalScreen` | seeded past date | `'Minimal tanggal besok'`; the add screen's picker prevents past dates, so use seeded edit data |
| `EditRiwayatScreen` | empty title / cost `999` / cost `0` | two top notifs / valid (`edit_riwayat_screen.dart:318-335`) |
| `RegisterScreen` | password `12345`, `abcde1`, `ABC123`, 9 chars | invalid (<6), invalid (no digit/letter), valid but hint still asks for lowercase, truncated to 8 by formatter |
| `LoginScreen` | empty fields / invalid email | top notif / inline email error; login has no length rule |
| `UbahPasswordScreen` | new == old, `1-999`, mismatch, 6 chars | respective top notifs; 6+ letter+digit accepted regardless of upper/special |
| `VerifOtpScreen` | 5 digits / pasted 6 digits | error shake + notif / digits distributed across boxes |
| `EditProfilScreen` | email formats | uses a different regex than auth (`edit_profile_screen.dart:168-171`) |

Assert `showTopNotif` text through the root overlay, then `pump(const Duration(seconds: 3))` to expire its timer. For multi-error forms, assert all six texts at once.

### Thousand-format matrix

| Target | Input | Expected |
| --- | --- | --- |
| add/detail asset price (`TextField` #1) | `1000` | `1.000` |
| add asset price | `Rp 2500000` | `2.500.000` (digits-only filter first) |
| add asset price | `0001` | displays `0.001`; submit still fails min price (parsed as 1) |
| `EditRiwayatScreen` cost | `0001` | `1` (formatter parses to int) |
| `EditJadwal`/`TambahJadwal` cost | `1500000` | `1.500.000` via `onChanged` |
| `DetailJadwalScreen` display | `150000` / `150000.6` | `Rp 150.000` / `Rp 150.001` (rounds) |
| service/display parsers | `"Rp 1.000"`, `null`, `"1.500,50"` | `1000`, `0`, `150050` (document the decimal quirk) |
| `EditJadwalScreen` initial `estimatedCost: 0` | open edit | cost field is empty, not `"0"` |

### Schedule-status matrix

Status labels are private methods fed by Firestore streams. Without a `lib/` seam, seed data via the emulator (Tier 2):

| Screen | Seeded `scheduledAt` | Expected label |
| --- | --- | --- |
| Home | yesterday / today / tomorrow / +2 days | `Terlambat 1 Hari` / `Hari Ini` / `Besok` / `2 Hari Lagi` |
| Jadwal | yesterday / today / +3 days | `Terlewat / HH.mm WIB` / `Hari ini / HH.mm WIB` / `3 Hari / HH.mm WIB`; badge red ≤3 days, amber 4–15, green ≥16 |
| Notifikasi | yesterday / today / +1 / +2 | `Terlewat 1 Hari` / `Hari Ini` / `Besok` / `2 Hari Lagi`; “Besok” message mentions budget only for types containing `perbaikan`/`penggantian` |
| all | `isCompleted: true` or `status: completed/selesai` | excluded from Home; Jadwal/Notifikasi only show `status: pending` |

Home auto-opens an overdue dialog once per screen instance; either assert it for the overdue case or seed future dates for label tests. Await the 600 ms skeleton timer before asserting.

### Service-logic matrix

- **Tier 1, direct unit tests:** `JadwalService.parseMaintenanceTypes` / `formatMaintenanceTypes` (static, no Firebase): list precedence, blank filtering, `"A & B"` split, empty fallback `'Perawatan'`, join with `' & '`. Also test live theme helpers with `SharedPreferences` mocks.
- **Tier 1, plugin channel:** `NotificationService.scheduleMaintenanceReminder` / `cancelMaintenanceReminder` with a mock `dexterous.com/flutter/local_notifications` channel. Assert two cancellations + day-of scheduling for future dates, H-1 skipped when <24 h away, no scheduling for past dates. IDs are `(scheduleId.hashCode & 0x3FFFFFFF) * 2` and `+1`; assert the relationship/parity, not a literal hash.
- **Tier 2, emulator:** Asset duplicate normalization (`asset_service.dart:51-98`): `"MacBook-Pro 14"` conflicts with `"macbook pro 14"`; `"Dell Latitude 5320 TS"` does not conflict with `"Dell Latitude 5340"`; `allowDuplicate` bypasses; `excludeDocId` skips self.
- **Tier 2, emulator:** `deleteAsset` cascade, `addMaintenanceRecord` + `syncLatestMaintenanceToAsset` (latest by `completedAt`/`createdAt`, `"Rp 1.000"` formatting, `detail > notes > title`, empty history resets to `'-'`/`'Rp 0'`), schedule duplicate rules (`jadwal_service.dart:86-144`: same minute + same title/overlap; same day + same title + overlap; different types safe; pending-only), `tandaiSelesai` writes `status: completed`, a history row with numeric `cost`, asset `lastMaintenance`, and cancels the reminder.
- **Tier 2, emulator + HTTP fake:** OTP expiry (5 min), wrong code, missing email, and Vercel error mapping. `http.post` is top-level, so intercept with `HttpOverrides`/a local fake; there is no client injection.

### Tier 2 — emulator integration tests

`fake_cloud_firestore` cannot attach to static `.instance`, so service and status tests need a real backend:

1. Add `integration_test` (SDK) as a dev dependency and an `emulators` block to `firebase.json` (auth 9099, firestore 8080). This edits config/test files only, not `lib/`.
2. Start `firebase emulators:start --only auth,firestore` (requires `firebase-tools`/Java).
3. On a device/emulator: `FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099)` and `FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8080)` (Android host loopback is `10.0.2.2`, not `localhost`).
4. Create/sign in a test user, seed `users/{uid}/...`, and clear or use a unique uid per test so ordering doesn't matter.
5. Run `flutter test integration_test -d <device-id> -r expanded`.

### Known limits (do not fake coverage)

- Private helpers (`_formatRupiah`, `_RibuanFormatter`, `_formatCountdownDanJam`, `_getCountdownBadgeStyle`, `_normalizeAssetName`) cannot be imported or invoked from tests; Flutter has no reflection. Exercise them through public widgets or services.
- `JadwalScreen`, `NotifikasiScreen`, and `HomeScreen` have no stream injection, so status tests need seeded data. Seeding via `FirebaseFirestorePlatform.instance` + `FirebaseAuthPlatform.instance` fakes works on plain `flutter test` (see `test/keepora_whitebox_test.dart`); an emulator is only needed when exercising real reads/writes through the service methods themselves. `DetailJadwalScreen` only renders provided `data` and does not show status.
- Direct unit tests for private helpers would require extracting pure logic into `lib/utils` and/or adding constructor injection. That is a production change and needs explicit approval; do not sneak it into a test task.
- `test/keepora_whitebox_test.dart` replaces `FirebaseFirestorePlatform`/`FirebaseAuthPlatform` with in-memory fakes (via `MockPlatformInterfaceMixin`), which is the only seam that works without editing `lib/`. If the `test/` directory is ever removed, `flutter test` exits with “Test directory 'test' not found” — create it before claiming tests pass.
