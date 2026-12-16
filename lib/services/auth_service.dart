import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Hasil pemeriksaan sesi aktif ke server Firebase.
enum SessionCheckResult {
  valid,
  signedOut,
  userNotFound,
  userDisabled,
  invalidToken,
  failed,
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Menandai apakah logout terakhir dipicu langsung oleh pengguna
  /// (mis. tombol keluar di layar Akun/Profil), sehingga listener
  /// `userChanges()` tidak salah mengira sesi berakhir karena akun dihapus.
  static bool _signOutRequested = false;
  static bool get isSignOutRequested => _signOutRequested;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  Stream<User?> get userChanges => _auth.userChanges();
  User? get currentUser => _auth.currentUser;

  // Validasi sesi ke server Firebase. Cache sesi lokal masih bisa berisi akun
  // yang sudah dihapus/dinonaktifkan dari Firebase Console, jadi reload() ke
  // server diperlukan untuk mendeteksinya.
  Future<SessionCheckResult> validateSession() async {
    final user = _auth.currentUser;
    if (user == null) return SessionCheckResult.signedOut;

    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          return SessionCheckResult.userNotFound;
        case 'user-disabled':
          return SessionCheckResult.userDisabled;
        case 'invalid-user-token':
          return SessionCheckResult.invalidToken;
        default:
          return SessionCheckResult.failed;
      }
    } catch (_) {
      // Gangguan jaringan / platform tidak mendukung reload: jangan paksa
      // logout, validasi akan dicoba lagi saat aplikasi kembali aktif.
      return SessionCheckResult.failed;
    }

    if (_auth.currentUser == null) return SessionCheckResult.signedOut;
    return SessionCheckResult.valid;
  }

  // Registrasi Akun + Kirim Link Verifikasi Email
  Future<UserCredential?> signUp({
    required String email,
    required String password,
    String? name,
  }) async {
    _signOutRequested = false;
    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        await credential.user!.sendEmailVerification();

        await _firestore.collection('users').doc(credential.user!.uid).set({
          'uid': credential.user!.uid,
          'name': name ?? 'Pengguna Keepora',
          'email': email,
          'role': 'user',
          'is_verified': false,
          'created_at': FieldValue.serverTimestamp(),
        });
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Gagal mendaftarkan akun. Silakan coba lagi.';
    }
  }

  // Login - wajib email terverifikasi
  Future<UserCredential?> signIn({
    required String email,
    required String password,
  }) async {
    _signOutRequested = false;
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      await credential.user!.reload();
      User? updatedUser = _auth.currentUser;

      if (updatedUser != null && !updatedUser.emailVerified) {
        await updatedUser.sendEmailVerification();
        await _auth.signOut();
        throw 'Email Anda belum diverifikasi. Kami telah mengirimkan ulang tautan verifikasi ke email asli Anda. Silakan periksa inbox/spam email Anda.';
      }

      if (updatedUser != null && updatedUser.emailVerified) {
        await _firestore.collection('users').doc(updatedUser.uid).set({
          'email': updatedUser.email ?? email,
          'is_verified': true,
          'pendingNewEmail': FieldValue.delete(),
        }, SetOptions(merge: true));
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      if (e is String) rethrow;
      throw 'Gagal masuk. Silakan coba lagi.';
    }
  }

  // Ganti Email Langsung Tanpa Dialog Password
  Future<void> requestEmailChange({required String newEmail}) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw 'Sesi pengguna tidak ditemukan. Silakan login ulang.';
    }

    final cleanNewEmail = newEmail.trim();
    if (user.email!.trim().toLowerCase() == cleanNewEmail.toLowerCase()) {
      throw 'Email baru tidak boleh sama dengan email saat ini.';
    }

    try {
      await user.reload();
      final freshUser = _auth.currentUser ?? user;
      await freshUser.verifyBeforeUpdateEmail(cleanNewEmail);

      await _firestore.collection('users').doc(freshUser.uid).set({
        'pendingNewEmail': cleanNewEmail,
      }, SetOptions(merge: true));
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      if (e is String) rethrow;
      throw 'Gagal mengirim link verifikasi email.';
    }
  }

  // Cek & sinkronkan email baru ke Firestore sebelum auto-logout
  Future<String?> syncUpdatedEmailIfVerified() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-token-expired') {
        rethrow;
      }
    }

    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null) return null;

    final doc =
        await _firestore.collection('users').doc(refreshedUser.uid).get();
    final currentFirestoreEmail = (doc.data()?['email'] ?? '').toString();
    final authEmail = refreshedUser.email ?? '';

    if (authEmail.isNotEmpty && authEmail != currentFirestoreEmail) {
      await _firestore.collection('users').doc(refreshedUser.uid).set({
        'email': authEmail,
        'is_verified': true,
        'pendingNewEmail': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return authEmail;
    }

    return null;
  }

  Future<void> cancelPendingEmailChange() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).set({
      'pendingNewEmail': FieldValue.delete(),
    }, SetOptions(merge: true));
  }

  // Lupa Password
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Gagal mengirim email reset password.';
    }
  }

  // Keluar Akun
  Future<void> signOut() async {
    _signOutRequested = true;
    await _auth.signOut();
  }

  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Email tidak terdaftar atau telah diubah. Silakan periksa kembali.';
      case 'wrong-password':
        return 'Password yang Anda masukkan salah.';
      case 'invalid-credential':
        return 'Email tidak terdaftar atau password yang Anda masukkan salah.';
      case 'email-already-in-use':
        return 'Email baru ini sudah digunakan oleh akun lain.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'invalid-email':
        return 'Format email tidak valid atau domain email tidak dapat digunakan.';
      case 'requires-recent-login':
        return 'Sesi login Anda sudah terlalu lama. Silakan logout dan login ulang terlebih dahulu untuk mengganti email.';
      case 'too-many-requests':
        return 'Terlalu banyak permintaan pengiriman email. Tunggu beberapa saat lalu coba lagi.';
      default:
        return 'Terjadi kesalahan pada layanan autentikasi (${e.code}).';
    }
  }
}