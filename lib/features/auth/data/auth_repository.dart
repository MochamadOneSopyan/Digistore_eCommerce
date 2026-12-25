import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:digistore/core/services/email_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
    emailService: ref.watch(emailServiceProvider),
  );
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// UID pengguna aktif. Provider yang memuat data milik pengguna harus
/// memantau ini supaya datanya berganti saat akun berganti.
final currentUidProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider.select((state) => state.value?.uid));
});

class AuthRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final EmailService? emailService;
  bool _googleInitialized = false;

  AuthRepository({
    required this.auth,
    required this.firestore,
    this.emailService,
  });

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  Stream<User?> get authStateChanges => auth.authStateChanges();
  User? get currentUser => auth.currentUser;

  Future<void> signIn({required String email, required String password}) async {
    try {
      await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapAuthError(e);
    } catch (e) {
      throw 'Terjadi kesalahan saat masuk: $e';
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    bool emailOtpVerified = false,
  }) async {
    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(name.trim());
        try {
          await firestore.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'name': name.trim(),
            'email': email.trim(),
            'phone': phone.trim(),
            'address': '',
            'role': 'customer',
            'emailOtpVerified': emailOtpVerified,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // Tangani jika Firestore belum dikonfigurasi
        }

        // SP017 - Email successful registration
        emailService?.sendRegistrationSuccess(
          to: email.trim(),
          name: name.trim(),
        );
      }
    } on FirebaseAuthException catch (e) {
      throw _mapAuthError(e);
    } catch (e) {
      throw 'Terjadi kesalahan saat pendaftaran: $e';
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
      // SP026 - Reset password notification
      emailService?.sendPasswordResetNotice(to: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapAuthError(e);
    } catch (e) {
      throw 'Gagal mengirim email reset password: $e';
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw 'Token autentikasi Google tidak tersedia. Periksa konfigurasi SHA-1 & Firebase.';
      }

      final authz = await googleUser.authorizationClient
          .authorizationForScopes(['email']);

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: authz?.accessToken,
      );

      final userCredential = await auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user != null) {
        try {
          final userDoc = firestore.collection('users').doc(user.uid);
          final snap = await userDoc.get();
          if (!snap.exists) {
            await userDoc.set({
              'uid': user.uid,
              'name': (user.displayName ?? '').trim().isNotEmpty
                  ? user.displayName!.trim()
                  : 'Pelanggan DigiStore',
              'email': user.email ?? googleUser.email,
              'phone': user.phoneNumber ?? '',
              'address': '',
              'role': 'customer',
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        } catch (_) {
          // Abaikan jika Firestore gagal menulis profil awal
        }
      }
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw 'Masuk dengan Google dibatalkan.';
      }
      throw 'Gagal masuk dengan Google (${e.code.name}): ${e.description ?? 'Periksa SHA-1 di Firebase Console.'}';
    } on FirebaseAuthException catch (e) {
      throw _mapAuthError(e);
    } catch (e) {
      if (e is String) rethrow;
      throw 'Terjadi kesalahan saat masuk dengan Google: $e';
    }
  }

  Future<void> signOut() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {}
    await auth.signOut();
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'operation-not-allowed':
        return 'Layanan Email & Password belum diaktifkan di Firebase Console.';
      case 'user-not-found':
      case 'invalid-credential':
        return 'Email atau kata sandi tidak sesuai.';
      case 'wrong-password':
        return 'Kata sandi yang Anda masukkan salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 'weak-password':
        return 'Kata sandi minimal harus 6 karakter.';
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba beberapa saat lagi.';
      case 'network-request-failed':
        return 'Gagal terhubung ke jaringan. Periksa koneksi internet Anda.';
      default:
        return e.message ?? 'Terjadi kesalahan autentikasi (${e.code}).';
    }
  }
}
