import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';

/// State management autentikasi pengguna menggunakan [ChangeNotifier] dan [AuthService].
/// Menjaga sesi tetap aktif melalui stream `authStateChanges` untuk [AuthGate].
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    AuthService? authService,
    bool initialAuthenticated = false,
    String? initialEmail,
    String? initialUid,
  })  : _authService = authService ?? FirebaseAuthService(),
        _listenToAuthStream = authService != null || !initialAuthenticated,
        _user = initialAuthenticated
            ? AuthUser(
                uid: initialUid ?? 'test_uid_1',
                email: initialEmail ?? 'demo@ambajaya.local',
              )
            : null {
    if (_listenToAuthStream) {
      _authSubscription = _authService.authStateChanges.listen(
        (user) {
          if (_disposed) return;
          if (_user?.uid != user?.uid || _user?.email != user?.email) {
            _user = user;
            _safeNotify();
          }
        },
        onError: (_) {},
      );
    }
  }

  final AuthService _authService;
  final bool _listenToAuthStream;

  StreamSubscription<AuthUser?>? _authSubscription;
  AuthUser? _user;
  bool _isBusy = false;
  String? _errorMessage;
  bool _disposed = false;

  bool get isAuthenticated => _user != null;
  AuthUser? get currentUser => _user;
  String? get uid => _user?.uid;
  String? get userEmail => _user?.email;
  String? get displayName => _user?.displayName;
  bool get emailVerified => _user?.emailVerified ?? false;
  DateTime? get createdAt => _user?.createdAt;
  DateTime? get lastSignInAt => _user?.lastSignInAt;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || password.length < 6) {
      _errorMessage = 'Email atau kata sandi tidak valid (minimal 6 karakter).';
      _safeNotify();
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _safeNotify();

    try {
      _user = await _authService.signInWithEmail(
        email: trimmed,
        password: password,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return false;
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
  }) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || password.length < 6) {
      _errorMessage = 'Email atau kata sandi tidak valid (minimal 6 karakter).';
      _safeNotify();
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    _safeNotify();

    try {
      _user = await _authService.registerWithEmail(
        email: trimmed,
        password: password,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
      return false;
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  Future<void> signOut() async {
    _errorMessage = null;
    try {
      if (_listenToAuthStream) {
        await _authService.signOut();
      }
    } finally {
      _user = null;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }
}
