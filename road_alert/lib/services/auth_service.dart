import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';
import 'supabase_service.dart';

class AuthService {
  GoTrueClient get _auth => SupabaseService.client.auth;

  Session? get currentSession => _auth.currentSession;
  Stream<AuthState> get authChanges => _auth.onAuthStateChange;

  Future<AuthResponse> signIn(String email, String password) =>
      _auth.signInWithPassword(email: email.trim(), password: password);

  /// The role is NEVER sent from the client: the database trigger always
  /// creates new profiles as 'citizen'.
  Future<AuthResponse> signUp(String fullName, String email, String password) =>
      _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
        emailRedirectTo: AppConstants.oauthRedirect,
      );

  Future<void> signOut() => _auth.signOut();

  Future<void> resetPassword(String email) => _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: AppConstants.oauthRedirect,
      );

  Future<void> updatePassword(String newPassword) =>
      _auth.updateUser(UserAttributes(password: newPassword));

  Future<void> signInWithOAuth(OAuthProvider provider) =>
      _auth.signInWithOAuth(provider, redirectTo: AppConstants.oauthRedirect);

  Future<UserModel?> fetchProfile(String userId) async {
    final row = await SupabaseService.client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : UserModel.fromJson(row);
  }
}
