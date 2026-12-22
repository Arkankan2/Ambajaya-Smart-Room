import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Representasi ringan pengguna terautentikasi dari Firebase Authentication.
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.emailVerified = false,
    this.createdAt,
    this.lastSignInAt,
  });

  final String uid;
  final String email;
  final String? displayName;
  final bool emailVerified;
  final DateTime? createdAt;
  final DateTime? lastSignInAt;
}

/// Kontrak layanan autentikasi agar terpisah dari UI dan mudah diuji dengan fake.
abstract class AuthService {
  Stream<AuthUser?> get authStateChanges;
  AuthUser? get currentUser;

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Implementasi Firebase Authentication (Email & Kata Sandi) dengan sesi persisten.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _injectedAuth = auth;

  final FirebaseAuth? _injectedAuth;

  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  Future<void> _ensureInitialized() async {
    if (_injectedAuth == null && Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  }

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      emailVerified: user.emailVerified,
      createdAt: user.metadata.creationTime,
      lastSignInAt: user.metadata.lastSignInTime,
    );
  }

  @override
  Stream<AuthUser?> get authStateChanges async* {
    await _ensureInitialized();
    yield* _auth.authStateChanges().map(_mapUser);
  }

  @override
  AuthUser? get currentUser {
    if (_injectedAuth == null && Firebase.apps.isEmpty) return null;
    return _mapUser(_auth.currentUser);
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _ensureInitialized();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final mapped = _mapUser(credential.user);
      if (mapped == null) {
        throw StateError('Pengguna tidak ditemukan setelah masuk.');
      }
      return mapped;
    } on FirebaseAuthException catch (e) {
      throw StateError(_friendlyAuthError(e));
    }
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
  }) async {
    await _ensureInitialized();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final mapped = _mapUser(credential.user);
      if (mapped == null) {
        throw StateError('Gagal membuat akun pengguna.');
      }
      return mapped;
    } on FirebaseAuthException catch (e) {
      throw StateError(_friendlyAuthError(e));
    }
  }

  @override
  Future<void> signOut() async {
    await _ensureInitialized();
    await _auth.signOut();
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan masuk.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah (minimal 6 karakter).';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah.';
      case 'operation-not-allowed':
        return 'Login Email/Password belum diaktifkan di Firebase Console.';
      default:
        return 'Autentikasi gagal (${e.code}): ${e.message ?? ''}';
    }
  }
}
