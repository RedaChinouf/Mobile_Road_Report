import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../welcome/welcome_screen.dart';
import 'login_screen.dart';
import 'reset_password_screen.dart';

/// Single source of truth for "which app am I in": driven by session + role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.status == AuthStatus.unknown) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.passwordRecovery && auth.status == AuthStatus.signedIn) {
      return const ResetPasswordScreen();
    }
    if (auth.status == AuthStatus.signedOut || auth.profile == null) {
      return const LoginScreen();
    }
    return const WelcomeScreen();
  }
}
