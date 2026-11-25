import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

//import 'signup_page.dart';
import 'login_page.dart';

// "async" because Supabase.initialize needs to be awaited
void main() async {
  await Supabase.initialize(
    publishableKey: "sb_publishable_e2-Scar1nn0YBhbkyoPHlg_gMxyfBM6",
    url: "https://rzsihoxfemeustsjlfni.supabase.co/rest/v1/",
  );
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      //you see LoginPage when you open the app
      home: LoginPage(),
    ),
  );
}
