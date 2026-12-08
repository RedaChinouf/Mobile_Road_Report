import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'; //import the mapbox maps flutter package
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:auth/login_page.dart';
import 'package:auth/new_reclamation_page.dart';

//thise line will creat a class called HomePage that will be used to display the home page of the app , it will inherite from StatefulWidget class

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState(); //
}

class _HomePageState extends State<HomePage> {
  // Logout function
  Future<void> logout() async {
    // 1. Logout from Supabase
    await Supabase.instance.client.auth.signOut();

    // 2. Reset Remember me
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rememberMe', false);

    // 3. Go back to Login page
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
      (route) => false,
    );
  }
// Ouvre la page de création d'une nouvelle réclamation
  void _ouvrirNouvelleReclamation() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (pageContext) => NewReclamationPage(
          onCreated: () {
            // Ferme NewReclamationPage et revient sur la carte
            Navigator.of(pageContext).pop();
          },
        ),
      ),
    );
  }
  MapboxMap? mapboxMap; //thise line will creat a variable called mapboxMap that will be used to display the mapbox map

  @override
  //thise is the insterface page
  Widget build(BuildContext context) {
    //the main structure
    return Scaffold(
      // Top bar of the HomePage
      appBar: AppBar(
        title: const Text('RoadAlert'),

        // Buttons on the right side
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',

            // When user presses the button
            onPressed: logout,
          ),
        ],
      ),
    
      body: MapWidget(
        key: const ValueKey("mapwidget"), // thise is a simple line of code that will creat a key for he map widget
        //thise line will initalise the position of the camera

        //In Mapbox v3, cameraOptions was removed and replaced with viewport
        //CameraOptions => CameraViewportState
        viewport: CameraViewportState(
          center: Point(
            coordinates: Position(
              -1.9076000, // longitude of the camera position
              30.00000000, // latitude of the camera position
            ), // the veiw of the camera will be set to the position of the coordinatesa
          ),
          zoom: 12.0, // the initial zooming
          // thise line will get the control of the map for later use
        ), // thise line will get the control of the map for later use
        onMapCreated: (MapboxMap controller) {
          mapboxMap = controller; // thise line will set the mapboxMap variable to the controller of the map
        },
      ),

        floatingActionButton: FloatingActionButton(
        onPressed: _ouvrirNouvelleReclamation,
        tooltip: 'Nouvelle réclamation',
        backgroundColor: Colors.amber,
        child: const Icon(Icons.add),
      ),
    );
  }
}
