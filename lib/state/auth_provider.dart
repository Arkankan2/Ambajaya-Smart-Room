import 'package:flutter/foundation.dart';

/// State management autentikasi pengguna menggunakan [ChangeNotifier].
/// Pada Tahap 2 mengelola sesi lokal sebelum disambungkan ke Firebase Auth di Tahap 5.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    bool initialAuthenticated = false,
    String? initialEmail,
  })  : _isAuthenticated = initialAuthenticated,
        _userEmail = initialAuthenticated
            ? (initialEmail ?? 'demo@ambajaya.local')
            : null;

  bool _isAuthenticated;
  String? _userEmail;
  bool _isBusy = false;
  String? _errorMessage;

  bool get isAuthenticated => _isAuthenticated;
  String? get userEmail => _userEmail;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    final trimmed = email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || password.length < 6) {
      _isBusy = false;
      _errorMessage = 'Email atau kata sandi tidak valid.';
      notifyListeners();
      return false;
    }

    _isAuthenticated = true;
    _userEmail = trimmed;
    _isBusy = false;
    notifyListeners();
    return true;
  }

  Future<bool> register({
    required String email,
    required String password,
  }) {
    return signIn(email: email, password: password);
  }

  void signInDemo() {
    _isAuthenticated = true;
    _userEmail = 'demo@ambajaya.local';
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> signOut() async {
    _isAuthenticated = false;
    _userEmail = null;
    _errorMessage = null;
    notifyListeners();
  }
}
