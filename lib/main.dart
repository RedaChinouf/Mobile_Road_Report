import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'; // import the Mapbox Maps Flutter package
//import 'signup_page.dart';
import 'login_page.dart';
//import 'map_page.dart';
import 'home_page.dart';


// "async" because Supabase.initialize needs to be awaited
void main() async {

  // thise line is needed to unsure that flutter engine is started before supabase
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    publishableKey: "sb_publishable_e2-Scar1nn0YBhbkyoPHlg_gMxyfBM6",
    url: "https://rzsihoxfemeustsjlfni.supabase.co/rest/v1/",
  );
  //thise line use the MapboxOption to set the acces token for mapbox maps flutter package
  MapboxOptions.setAccessToken("pk.eyJ1IjoiYXltYW5ldGFiaWJpYTMwIiwiYSI6ImNtd3h6MWg5NTA1bXoyenM3MnM3NzMxejAifQ.xzAy6qV2Wl0gS7GgIoglhg");
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      //you see LoginPage when you open the app
      home: LoginPage(),
    ),
  );
}
