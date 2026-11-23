import 'package:latlong2/latlong.dart';

/// Central configuration. The publishable key is safe to ship in the client:
/// security is enforced by Row Level Security (see supabase/*.sql).
/// NEVER put a service_role key in this app.
class AppConstants {
  static const supabaseUrl = 'https://rzsihoxfemeustsjlfni.supabase.co';
  static const supabaseAnonKey = 'sb_publishable_e2-Scar1nn0YBhbkyoPHlg_gMxyfBM6';

  static const reportImagesBucket = 'report-images';
  static const oauthRedirect = 'io.supabase.roadalert://login-callback/';
  static const maxPhotos = 5;

  /// Fallback map center (Rabat) when GPS is unavailable.
  static const defaultCenter = LatLng(34.0209, -6.8416);

  static const prefRememberMe = 'remember_me';
  static const prefRememberedEmail = 'remembered_email';
}
