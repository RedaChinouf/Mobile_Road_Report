import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'; //import the mapbox maps flutter package

//thise line will creat a class called HomePage that will be used to display the home page of the app , it will inherite from StatefulWidget class

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState(); //
}

class _HomePageState extends State<HomePage> {
  MapboxMap? mapboxMap; //thise line will creat a variable called mapboxMap that will be used to display the mapbox map

  @override
  //thise is the insterface page
  Widget build(BuildContext context) {
    //the main structure
    return Scaffold(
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
    );
  }
}
