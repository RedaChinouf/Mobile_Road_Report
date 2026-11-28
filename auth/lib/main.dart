import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'; // import the Mapbox Maps Flutter package
import 'package:shared_preferences/shared_preferences.dart'; //Persistent key-value storage, used to save the "Remember me" choice.

//import 'signup_page.dart';
import 'login_page.dart';
//import 'map_page.dart';
import 'home_page.dart';

// "async" because Supabase.initialize needs to be awaited
void main() async {
  await Supabase.initialize(
    publishableKey: "sb_publishable_e2-Scar1nn0YBhbkyoPHlg_gMxyfBM6",
    url: "https://rzsihoxfemeustsjlfni.supabase.co",
  );
  //thise line use the MapboxOption to set the acces token for mapbox maps flutter package
  MapboxOptions.setAccessToken(
    "pk.eyJ1IjoiYXltYW5ldGFiaWJpYTMwIiwiYSI6ImNtd3h6MWg5NTA1bXoyenM3MnM3NzMxejAifQ.xzAy6qV2Wl0gS7GgIoglhg",
  );

  // Get saved preferences
  final prefs = await SharedPreferences.getInstance();
  // Read Remember me choice
  final rememberMe = prefs.getBool('rememberMe') ?? false;
  // Check if a Supabase session exists
  final session = Supabase.instance.client.auth.currentSession;

  // Choose the first page
  Widget firstPage;
  // If Remember me is not checked, log out
  if (rememberMe && session != null) {
    // Remember me is checked and user is connected
    firstPage = const HomePage();
  } else {
    // Remember me is not checked
    // Disconnect from Supabase
    await Supabase.instance.client.auth.signOut();
    firstPage = const LoginPage();
  }

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      //you see home page or login page when you open the app
      home: firstPage,
    ),
  );
}
