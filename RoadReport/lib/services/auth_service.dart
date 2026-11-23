import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _rememberKey = 'remember_me';

  SupabaseClient get _client => Supabase.instance.client;
  Session? get session => _client.auth.currentSession;
  User? get user => _client.auth.currentUser;

  Future<AuthResponse> signUp({
    required String fullName,
    required String email,
    required String password,
  }) {
    return _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()}, // saved in user metadata
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final res = await _client.auth
        .signInWithPassword(email: email.trim(), password: password);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberKey, rememberMe);
    return res;
  }

  Future<void> sendResetEmail(String email) =>
      _client.auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() => _client.auth.signOut();

  /// Used by the splash screen: true if the user should skip the login screen.
  Future<bool> shouldAutoLogin() async {
    if (session == null) return false;
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_rememberKey) ?? false;
    if (!remember) {
      await signOut();
      return false;
    }
    return true;
  }

  /// Converts technical errors into clean messages for the user.
  static String errorMessage(Object e) {
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) return 'Incorrect email or password';
      if (m.contains('email not confirmed')) {
        return 'Please confirm your email first';
      }
      if (m.contains('already registered')) {
        return 'This email is already registered';
      }
      if (m.contains('rate limit')) {
        return 'Too many attempts. Please try again later';
      }
      if (m.contains('socket') || m.contains('host lookup')) {
        return 'No internet connection';
      }
      return e.message;
    }
    return 'Something went wrong. Please try again';
  }
}