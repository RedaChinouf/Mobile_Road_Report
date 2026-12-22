import 'package:material_ui/material_ui.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'home_page.dart';
import 'login_page.dart';

/// Initialise les services avant de choisir l’écran de départ.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseKey = String.fromEnvironment('SUPABASE_KEY');

  await Supabase.initialize(
    publishableKey: supabaseKey,
    url: supabaseUrl,
  );

  MapboxOptions.setAccessToken(
    "pk.eyJ1IjoiYXltYW5ldGFiaWJpYTMwIiwiYSI6ImNtd3h6MWg5NTA1bXoyenM3MnM3NzMxejAifQ.xzAy6qV2Wl0gS7GgIoglhg",
  );

  // Une session enregistrée ne suffit pas si la mémorisation est désactivée.
  final prefs = await SharedPreferences.getInstance();
  final rememberMe = prefs.getBool('rememberMe') ?? false;
  final session = Supabase.instance.client.auth.currentSession;

  Widget firstPage;
  if (rememberMe && session != null) {
    firstPage = const HomePage();
  } else {
    if (session != null) {
      await Supabase.instance.client.auth.signOut();
    }
    firstPage = const LoginPage();
  }

  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: firstPage));
}
