import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'pages/login_page.dart';
import 'state/auth_provider.dart';

/// Gerbang autentikasi aplikasi yang membaca status sesi dari [AuthProvider].
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authenticatedChild,
  });

  final Widget authenticatedChild;

  @override
  Widget build(BuildContext context) {
    final isAuthenticated =
        context.select<AuthProvider, bool>((auth) => auth.isAuthenticated);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: isAuthenticated
          ? KeyedSubtree(
              key: const ValueKey('authenticated_shell'),
              child: authenticatedChild,
            )
          : const KeyedSubtree(
              key: ValueKey('login_page'),
              child: LoginPage(),
            ),
    );
  }
}
