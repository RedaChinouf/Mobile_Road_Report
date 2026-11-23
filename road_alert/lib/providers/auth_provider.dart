import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, signedOut, signedIn }

class AuthResult {
  const AuthResult.ok({this.message, this.needsConfirmation = false}) : success = true;
  const AuthResult.error(this.message)
      : success = false,
        needsConfirmation = false;
  final bool success;
  final String? message;
  final bool needsConfirmation;
}

class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();
  StreamSubscription<AuthState>? _sub;

  AuthStatus status = AuthStatus.unknown;
  UserModel? profile;
  bool passwordRecovery = false;

  /// While true, the auth-state listener is ignored so that a login can be
  /// verified (e.g. employee role check) before the UI switches screens.
  bool _locked = false;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(AppConstants.prefRememberMe) ?? true;
    if (_service.currentSession != null && !remember) {
      try {
        await _service.signOut();
      } catch (_) {}
    }
    _sub = _service.authChanges.listen(_onAuthChange, onError: (_) {});
    await _syncWithSession();
  }

  Future<void> _syncWithSession() async {
    final session = _service.currentSession;
    if (session == null) {
      profile = null;
      status = AuthStatus.signedOut;
    } else {
      profile = await _loadProfile(session.user);
      status = AuthStatus.signedIn;
    }
    notifyListeners();
  }

  Future<UserModel> _loadProfile(User user) async {
    try {
      return await _service.fetchProfile(user.id) ?? UserModel.fromAuthUser(user);
    } catch (_) {
      return UserModel.fromAuthUser(user);
    }
  }

  Future<void> _onAuthChange(AuthState state) async {
    if (_locked) return;
    switch (state.event) {
      case AuthChangeEvent.passwordRecovery:
        passwordRecovery = true;
        if (state.session != null) {
          profile = await _loadProfile(state.session!.user);
          status = AuthStatus.signedIn;
        }
        notifyListeners();
        break;
      case AuthChangeEvent.signedOut:
        profile = null;
        passwordRecovery = false;
        status = AuthStatus.signedOut;
        notifyListeners();
        break;
      case AuthChangeEvent.signedIn:
      case AuthChangeEvent.initialSession:
      case AuthChangeEvent.userUpdated:
        final s = state.session;
        if (s != null && profile?.id != s.user.id) {
          profile = await _loadProfile(s.user);
          status = AuthStatus.signedIn;
          notifyListeners();
        }
        break;
      default:
        break;
    }
  }

  // ---------------------------------------------------------------- helpers
  String _friendly(Object e) {
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) return 'E-mail ou mot de passe incorrect.';
      if (m.contains('not confirmed')) {
        return 'Veuillez confirmer votre e-mail avant de vous connecter.';
      }
      if (m.contains('already registered') || m.contains('already been registered')) {
        return 'Un compte existe déjà avec cet e-mail.';
      }
      if (m.contains('rate limit') || m.contains('too many')) {
        return 'Trop de tentatives. Réessayez dans quelques minutes.';
      }
      if (m.contains('password')) return 'Mot de passe refusé : ${e.message}';
      return 'Une erreur est survenue. Réessayez.';
    }
    return 'Connexion impossible. Vérifiez votre connexion Internet.';
  }

  Future<String?> rememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(AppConstants.prefRememberMe) ?? true)) return null;
    return prefs.getString(AppConstants.prefRememberedEmail);
  }

  Future<void> _saveRemember(bool remember, String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefRememberMe, remember);
    if (remember) {
      await prefs.setString(AppConstants.prefRememberedEmail, email.trim());
    } else {
      await prefs.remove(AppConstants.prefRememberedEmail);
    }
  }

  // ---------------------------------------------------------------- actions
  Future<AuthResult> signIn(String email, String password,
      {required bool remember, required bool employeeOnly}) async {
    _locked = true;
    try {
      final res = await _service.signIn(email, password);
      final user = res.user;
      if (user == null) return const AuthResult.error('Connexion impossible.');
      final p = await _loadProfile(user);
      if (employeeOnly && !p.isEmployee) {
        await _service.signOut();
        return const AuthResult.error(
            'Accès refusé : ce compte n\'est pas autorisé comme agent communal.');
      }
      await _saveRemember(remember, email);
      profile = p;
      status = AuthStatus.signedIn;
      return const AuthResult.ok();
    } catch (e) {
      return AuthResult.error(_friendly(e));
    } finally {
      _locked = false;
      notifyListeners();
    }
  }

  Future<AuthResult> signUp(String fullName, String email, String password) async {
    _locked = true;
    try {
      final res = await _service.signUp(fullName, email, password);
      if (res.session == null) {
        return const AuthResult.ok(
          needsConfirmation: true,
          message: 'Compte créé ! Vérifiez votre e-mail pour le confirmer.',
        );
      }
      profile = await _loadProfile(res.session!.user);
      status = AuthStatus.signedIn;
      return const AuthResult.ok(message: 'Compte créé. Bienvenue sur RoadAlert !');
    } catch (e) {
      return AuthResult.error(_friendly(e));
    } finally {
      _locked = false;
      notifyListeners();
    }
  }

  /// Opens the browser; the session arrives through the deep link and the
  /// auth listener. Providers must be enabled in the Supabase dashboard.
  Future<AuthResult> signInWithProvider(OAuthProvider provider) async {
    try {
      await _service.signInWithOAuth(provider);
      return const AuthResult.ok();
    } catch (_) {
      return const AuthResult.error(
          'Connexion avec ce fournisseur indisponible. Vérifiez la configuration Supabase.');
    }
  }

  Future<AuthResult> sendPasswordReset(String email) async {
    try {
      await _service.resetPassword(email);
      return const AuthResult.ok(
          message: 'Si un compte existe, un lien de réinitialisation a été envoyé.');
    } catch (e) {
      return AuthResult.error(_friendly(e));
    }
  }

  Future<AuthResult> setNewPassword(String password) async {
    try {
      await _service.updatePassword(password);
      passwordRecovery = false;
      notifyListeners();
      return const AuthResult.ok(message: 'Mot de passe mis à jour.');
    } catch (e) {
      return AuthResult.error(_friendly(e));
    }
  }

  Future<void> signOut() async {
    try {
      await _service.signOut();
    } catch (_) {}
    profile = null;
    passwordRecovery = false;
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
