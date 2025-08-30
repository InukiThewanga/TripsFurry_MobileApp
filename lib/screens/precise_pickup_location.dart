import 'dart:async';

import 'package:flutter/material.dart';
// import 'package:furry_cab/Assistants/assistant_methods.dart';
// import 'package:furry_cab/global/global.dart';
// import 'package:furry_cab/global/map_key.dart';
// import 'package:furry_cab/info_Handler/app_info.dart';
// import 'package:furry_cab/models/directions.dart';
import 'package:furry_trips_test/Assistants/assistant_methods.dart';
import 'package:furry_trips_test/global/map_key.dart';
import 'package:furry_trips_test/info_handler/app_info.dart';
import 'package:furry_trips_test/models/directions.dart';
import 'package:geocoder2/geocoder2.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:location/location.dart' as loc;
import 'package:provider/provider.dart';

class PrecisePickUpScreen extends StatefulWidget {
  const PrecisePickUpScreen({super.key});

  @override
  State<PrecisePickUpScreen> createState() => _PrecisePickUpScreenState();
}

class _PrecisePickUpScreenState extends State<PrecisePickUpScreen> {
  LatLng? pickLocation;
  loc.Location location = loc.Location();
  String? _address;
  final Completer<GoogleMapController> _controllerGoogleMap = Completer();
  GoogleMapController? newGoogleMapController;

  Position? userCurrentPosition;
  double bottomPaddingOfMap = 0;

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(37.42796133580664, -122.085749655962),
    zoom: 14.4746,
  );

  Future<void> locateUserPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled.')),
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied')),
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Location permission permanently denied. Please enable it from settings.',
          ),
        ),
      );
      return;
    }

    Position cPosition = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    userCurrentPosition = cPosition;

    LatLng latLngPosition = LatLng(
      userCurrentPosition!.latitude,
      userCurrentPosition!.longitude,
    );

    CameraPosition cameraPosition = CameraPosition(
      target: latLngPosition,
      zoom: 15,
    );

    if (newGoogleMapController != null) {
      newGoogleMapController!.animateCamera(
        CameraUpdate.newCameraPosition(cameraPosition),
      );
    }

    String humanReadableAddress =
        await AssistantMethods.searchAddessForGeographicCoOrdinates(
          userCurrentPosition!,
          context,
        );
    print("Human-readable address: $humanReadableAddress");
  }

  Future<void> getAddressFromLatLng() async {
    try {
      GeoData data = await Geocoder2.getDataFromCoordinates(
        latitude: pickLocation!.latitude,
        longitude: pickLocation!.longitude,
        googleMapApiKey: mapKey,
      );

      Directions userPickUpAddress = Directions();
      userPickUpAddress.locationLatitude = pickLocation!.latitude;
      userPickUpAddress.locationLongitude = pickLocation!.longitude;
      userPickUpAddress.locationName = data.address;

      Provider.of<AppInfo>(
        context,
        listen: false,
      ).updatePickUpLocationAddress(userPickUpAddress);

      setState(() {
        _address = data.address;
      });
    } catch (e) {
      print("Error in geocoding: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            padding: EdgeInsets.only(top: 100, bottom: bottomPaddingOfMap),
            mapType: MapType.normal,
            myLocationEnabled: true,
            zoomGesturesEnabled: true,
            zoomControlsEnabled: true,
            initialCameraPosition: _kGooglePlex,
            onMapCreated: (GoogleMapController controller) {
              _controllerGoogleMap.complete(controller);
              newGoogleMapController = controller;
              setState(() {
                bottomPaddingOfMap = 50;
              });
              if (newGoogleMapController != null) {
                locateUserPosition();
              }
            },
            onCameraMove: (CameraPosition? position) {
              if (position != null && pickLocation != position.target) {
                setState(() {
                  pickLocation = position.target;
                });
              }
            },
            onCameraIdle: () {
              if (pickLocation != null) {
                getAddressFromLatLng();
              }
            },
          ),
          Align(
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.only(top: 60, bottom: 32.0),
              child: Image.asset(
                "images/travel.png",
                height: 45,
                width: 45,
                errorBuilder: (context, error, stackTrace) {
                  // This will show if the image fails to load
                  return Icon(
                    Icons.image_not_supported,
                    size: 45,
                    color: Colors.grey,
                  );
                },
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  textStyle: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                child: Text("Set Pet Pickup Location 🐾"),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
