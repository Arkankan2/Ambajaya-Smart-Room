import 'package:flutter/material.dart';
import 'pages/login_page.dart';

/// Gerbang autentikasi aplikasi (AuthGate).
/// Pada Tahap 1 mengelola sesi login lokal sementara; akan terhubung ke
/// Firebase Authentication pada Tahap 5.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.authenticatedBuilder,
    this.initialAuthenticated = false,
    this.initialEmail = 'demo@ambajaya.local',
  });

  final Widget Function(
    BuildContext context,
    String userEmail,
    VoidCallback onSignOut,
  ) authenticatedBuilder;
  final bool initialAuthenticated;
  final String initialEmail;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late bool _isAuthenticated;
  late String _userEmail;

  @override
  void initState() {
    super.initState();
    _isAuthenticated = widget.initialAuthenticated;
    _userEmail = widget.initialEmail;
  }

  void _handleSignedIn(String email) {
    setState(() {
      _isAuthenticated = true;
      _userEmail = email;
    });
  }

  void _handleSignOut() {
    setState(() {
      _isAuthenticated = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: _isAuthenticated
          ? KeyedSubtree(
              key: const ValueKey('authenticated_shell'),
              child: widget.authenticatedBuilder(
                context,
                _userEmail,
                _handleSignOut,
              ),
            )
          : KeyedSubtree(
              key: const ValueKey('login_page'),
              child: LoginPage(onAuthenticated: _handleSignedIn),
            ),
    );
  }
}
