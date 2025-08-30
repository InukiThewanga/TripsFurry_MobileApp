import 'dart:async';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_geofire/flutter_geofire.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:furry_trips_test/screens/login_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import '/widgets/floating_chat_button.dart';

enum RideStatus {
  none,
  requested,
  accepted,
  arrived,
  started,
  completed,
  cancelled,
}

class DriverHomeTab extends StatefulWidget {
  const DriverHomeTab({super.key});

  @override
  State<DriverHomeTab> createState() => _DriverHomeTabState();
}

class _DriverHomeTabState extends State<DriverHomeTab> {
  GoogleMapController? newGoogleMapController;
  final Completer<GoogleMapController> _controllerGoogleMap = Completer();
  Position? driverCurrentPosition;
  User? currentUser;
  String? driverVehicleType;
  Set<Marker> _markers = {};
  Set<Polyline> _polyLineSet = {};
  StreamSubscription<Position>? streamSubscriptionPosition;
  StreamSubscription<DocumentSnapshot>? _statusSubscription;
  StreamSubscription<QuerySnapshot>? _rideRequestsSubscription;
  StreamSubscription<DocumentSnapshot>? _acceptedRideSubscription;
  List<DocumentSnapshot> rideRequests = [];
  double rideRequestsContainerHeight = 0;
  String? acceptedRideId;
  Map<String, dynamic>? acceptedRideData;
  RideStatus rideStatus = RideStatus.none;
  bool isSelectingNewLocation = false;
  LatLng? newSelectedLocation;
  bool hasArrivedAtPickup = false;
  Timer? _routeUpdateTimer;
  List<LatLng>? _lastRouteCoordinates; // Cache for last route

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(6.0535, 80.2210), // Galle, Sri Lanka
    zoom: 14.4746,
  );

  LocationPermission? _locationPermission;
  String statusText = "Now Offline";
  Color buttonColor = Colors.grey;
  bool isDriverActive = false;
  bool isLoading = false;
  bool geofireInitialized = false;

  final String markerIconUrl =
      'https://www.pngall.com/wp-content/uploads/2016/04/Car-PNG-Clipart.png';
  final String userMarkerIconUrl =
      'https://www.pngall.com/wp-content/uploads/2016/04/Person.png';
  final String newLocationMarkerIconUrl =
      'https://www.pngall.com/wp-content/uploads/2016/04/Location-Pin.png';
  final String arrivedMarkerIconUrl =
      'https://www.pngall.com/wp-content/uploads/2016/04/Checkmark.png';

  @override
  void initState() {
    super.initState();
    _initializeDriver();
  }

  Future<void> _initializeDriver() async {
    setState(() => isLoading = true);
    currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _navigateToLogin();
      return;
    }
    await _checkLocationPermission();
    await _getDriverInfo();
    if (driverVehicleType == null) {
      print("Driver vehicle type not set, cannot proceed");
      Fluttertoast.showToast(
        msg:
            "Please set your vehicle info to start helping furry friends! 🚗🐾",
        backgroundColor: const Color(0xFFB77B57), // Main page button color
        textColor: const Color(0xFFFFF5E1), // Main page background
      );
      setState(() => isLoading = false);
      return;
    }

    await _restoreAcceptedRide();
    await _getCurrentDriverStatus();
    await _listenToRideRequests();
    if (isDriverActive) _startLocationUpdates();
    setState(() => isLoading = false);
  }

  Future<void> _restoreAcceptedRide() async {
    try {
      DocumentSnapshot driverDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();

      if (driverDoc.exists && driverDoc['acceptedRide'] != null) {
        var acceptedRide = driverDoc['acceptedRide'];
        String rideId = acceptedRide['rideId'];
        Map<String, dynamic> rideData = Map<String, dynamic>.from(
          acceptedRide['rideData'],
        );

        DocumentSnapshot rideDoc = await FirebaseFirestore.instance
            .collection('all_ride_requests')
            .doc(rideId)
            .get();

        if (rideDoc.exists && rideDoc['driver_id'] == currentUser!.uid) {
          setState(() {
            acceptedRideId = rideId;
            acceptedRideData = rideData;
            rideStatus = _mapFirestoreStatusToRideStatus(
              rideDoc['status'] ?? 'accepted',
            );
            hasArrivedAtPickup = rideDoc['pickup_arrived_at'] != null;
            print(
              "Restored accepted ride: $rideId with status: $rideStatus, arrived: $hasArrivedAtPickup",
            );
          });

          var pickup = rideData['pickup_location'];
          if (pickup != null &&
              pickup['latitude'] != null &&
              pickup['longitude'] != null) {
            LatLng pickupLatLng = LatLng(
              pickup['latitude'] as double,
              pickup['longitude'] as double,
            );

            _createMarkerIcon(
              hasArrivedAtPickup ? arrivedMarkerIconUrl : userMarkerIconUrl,
            ).then((pickupMarkerIcon) {
              setState(() {
                _markers.add(
                  Marker(
                    markerId: MarkerId('pickup_$rideId'),
                    position: pickupLatLng,
                    icon: pickupMarkerIcon,
                    infoWindow: InfoWindow(
                      title: hasArrivedAtPickup
                          ? 'Pickup Location (Arrived)'
                          : 'Pickup Location',
                      snippet:
                          rideData['pickup_location']?['name'] ?? 'Unknown',
                    ),
                  ),
                );
                print(
                  "Restored pickup marker for ride $rideId, arrived: $hasArrivedAtPickup",
                );
              });
            });

            if (driverCurrentPosition != null) {
              if (rideStatus == RideStatus.started ||
                  rideStatus == RideStatus.arrived) {
                var dropoff = rideData['dropoff_location'];
                if (dropoff != null &&
                    dropoff['latitude'] != null &&
                    dropoff['longitude'] != null) {
                  LatLng dropoffLatLng = LatLng(
                    dropoff['latitude'] as double,
                    dropoff['longitude'] as double,
                  );
                  await _drawPolyLineToDropoff(pickupLatLng, dropoffLatLng);
                }
              } else {
                await _drawPolyLineToPickup(pickupLatLng);
              }

              if (newGoogleMapController != null) {
                LatLngBounds bounds = LatLngBounds(
                  southwest: LatLng(
                    driverCurrentPosition!.latitude < pickupLatLng.latitude
                        ? driverCurrentPosition!.latitude
                        : pickupLatLng.latitude,
                    driverCurrentPosition!.longitude < pickupLatLng.longitude
                        ? driverCurrentPosition!.longitude
                        : pickupLatLng.longitude,
                  ),
                  northeast: LatLng(
                    driverCurrentPosition!.latitude > pickupLatLng.latitude
                        ? driverCurrentPosition!.latitude
                        : pickupLatLng.latitude,
                    driverCurrentPosition!.longitude > pickupLatLng.longitude
                        ? driverCurrentPosition!.longitude
                        : pickupLatLng.longitude,
                  ),
                );
                await newGoogleMapController!.animateCamera(
                  CameraUpdate.newLatLngBounds(bounds, 50),
                );
                print("Restored map camera for ride $rideId");
              }
            }
          }

          // Start monitoring the restored ride
          _startMonitoringAcceptedRide();
        } else {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser!.uid)
              .update({'acceptedRide': FieldValue.delete()});
          print(
            "Cleared stale accepted ride data for driver ${currentUser!.uid}",
          );
        }
      }
    } catch (e) {
      print("Error restoring accepted ride: $e");
      Fluttertoast.showToast(msg: "Failed to restore ride state: $e");
    }
  }

  RideStatus _mapFirestoreStatusToRideStatus(String status) {
    switch (status.toLowerCase()) {
      case 'requested':
        return RideStatus.requested;
      case 'accepted':
        return RideStatus.accepted;
      case 'arrived':
        return RideStatus.arrived;
      case 'started':
        return RideStatus.started;
      case 'completed':
        return RideStatus.completed;
      case 'cancelled':
        return RideStatus.cancelled;
      default:
        return RideStatus.none;
    }
  }

  Future<void> _checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Location services are disabled")),
        );
      }
      return;
    }

    _locationPermission = await Geolocator.checkPermission();
    if (_locationPermission == LocationPermission.denied) {
      _locationPermission = await Geolocator.requestPermission();
      if (_locationPermission != LocationPermission.whileInUse &&
          _locationPermission != LocationPermission.always) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Location permission is required")),
          );
        }
      }
    }
  }

  Future<void> _getDriverInfo() async {
    try {
      DocumentSnapshot snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();

      if (snap.exists) {
        setState(() {
          driverVehicleType =
              snap['vehicleType']?.toString().toLowerCase() ?? 'car';
          print("Driver vehicle type: $driverVehicleType");
        });
        if (driverVehicleType == null) {
          print("Warning: vehicleType is null for driver ${currentUser!.uid}");
          Fluttertoast.showToast(msg: "Driver vehicle type not set");
        }
      } else {
        print("Driver document does not exist for UID: ${currentUser!.uid}");
        Fluttertoast.showToast(msg: "Driver profile not found");
      }
    } catch (e) {
      print("Error getting driver info: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error getting driver info: $e")),
        );
      }
    }
  }

  Future<void> _getCurrentDriverStatus() async {
    try {
      DocumentSnapshot snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();

      if (snap.exists) {
        Map<String, dynamic> data = snap.data() as Map<String, dynamic>;
        setState(() {
          
          isDriverActive = data.containsKey('isAvailable')
              ? data['isAvailable'] ?? false
              : false;
          statusText = isDriverActive ? "Now Online" : "Now Offline";
          buttonColor = isDriverActive ? Colors.green : Colors.grey;
          print("Driver status: isAvailable = $isDriverActive");
        });

       
        if (!data.containsKey('isAvailable')) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser!.uid)
              .update({'isAvailable': false});
          print("Created isAvailable field with default value false");
        }
      } else {
        print(
          "Driver status document does not exist for UID: ${currentUser!.uid}",
        );
      
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser!.uid)
            .update({'isAvailable': false});
      }
    } catch (e) {
      print("Error getting driver status: $e");
      
      Fluttertoast.showToast(
        msg: "Error getting driver status",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      // Set default values
      setState(() {
        isDriverActive = false;
        statusText = "Now Offline";
        buttonColor = Colors.grey;
      });
    }
  }

  Future<void> _initializeGeofire() async {
    try {
      await Geofire.initialize("activeDrivers");
      geofireInitialized = true;
      print("GeoFire initialized successfully");
    } catch (e) {
      print("Error initializing GeoFire: $e");
      geofireInitialized = false;
    }
  }

  Future<void> _goOnline() async {
    setState(() => isLoading = true);
    try {
      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      driverCurrentPosition = pos;

      if (!geofireInitialized) {
        await _initializeGeofire();
      }

      if (geofireInitialized) {
        try {
          String driverId = currentUser!.uid;
          double latitude = driverCurrentPosition!.latitude;
          double longitude = driverCurrentPosition!.longitude;
          await Geofire.setLocation(driverId, latitude, longitude);
          print(
            "GeoFire location set for $driverId at ($latitude, $longitude)",
          );
        } catch (e) {
          print("Error setting GeoFire location: $e");
          throw Exception("GeoFire setLocation failed: $e");
        }
      } else {
        throw Exception("GeoFire not initialized");
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({
            'isAvailable': true,
            'lastOnline': FieldValue.serverTimestamp(),
          });

      _startLocationUpdates();

      _statusSubscription = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .snapshots()
          .listen((snapshot) {
            if (snapshot.exists && !(snapshot['isAvailable'] ?? false)) {
              _goOffline();
            }
          });

      setState(() {
        isDriverActive = true;
        statusText = "Now Online";
        buttonColor = Colors.green;
        isLoading = false;
      });

      Fluttertoast.showToast(
        msg: "Ready to help furry friends! You're now online 🐾✨",
        backgroundColor: const Color(0xFF4CAF50), 
        textColor: const Color(0xFFFFF5E1), 
      );
    } catch (e) {
      setState(() => isLoading = false);
      print("Error going online: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed to go online: $e")));
      }
    }
  }

  Future<void> _goOffline() async {
    setState(() => isLoading = true);
    try {
      if (geofireInitialized) {
        try {
          await Geofire.removeLocation(currentUser!.uid);
          print("GeoFire location removed for ${currentUser!.uid}");
        } catch (e) {
          print("Error removing GeoFire location: $e");
        }
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({
            'isAvailable': false,
            'lastOnline': FieldValue.serverTimestamp(),
          });

      _stopLocationUpdates();
      _statusSubscription?.cancel();
      _statusSubscription = null;
      _stopMonitoringAcceptedRide();

      setState(() {
        isDriverActive = false;
        statusText = "Now Offline";
        buttonColor = Colors.grey;
        isLoading = false;
        _markers.clear();
        _polyLineSet.clear();
        _lastRouteCoordinates = null;
        rideRequests.clear();
        acceptedRideId = null;
        acceptedRideData = null;
        rideStatus = RideStatus.none;
        isSelectingNewLocation = false;
        newSelectedLocation = null;
        hasArrivedAtPickup = false;
      });

      Fluttertoast.showToast(
        msg: "Taking a paws break! You're now offline 🐾😴",
        backgroundColor: const Color(0xFFB77B57), 
        textColor: const Color(0xFFFFF5E1), 
      );
    } catch (e) {
      setState(() => isLoading = false);
      print("Error going offline: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed to go offline: $e")));
      }
    }
  }

  Future<void> _markArrivedAtPickup(LatLng pickupLatLng) async {
    if (acceptedRideId == null || rideStatus != RideStatus.accepted) {
      print("Cannot mark arrived: No ride or invalid status ($rideStatus)");
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(acceptedRideId)
          .update({
            'status': 'arrived',
            'pickup_arrived_at': FieldValue.serverTimestamp(),
          });

      setState(() {
        rideStatus = RideStatus.arrived;
        hasArrivedAtPickup = true;
        _markers.removeWhere(
          (m) => m.markerId == MarkerId('pickup_$acceptedRideId'),
        );
        _createMarkerIcon(arrivedMarkerIconUrl).then((arrivedMarkerIcon) {
          setState(() {
            _markers.add(
              Marker(
                markerId: MarkerId('pickup_$acceptedRideId'),
                position: pickupLatLng,
                icon: arrivedMarkerIcon,
                infoWindow: InfoWindow(
                  title: 'Pickup Location (Arrived)',
                  snippet:
                      acceptedRideData!['pickup_location']?['name'] ??
                      'Unknown',
                ),
              ),
            );
            print("Marked arrival at pickup for ride $acceptedRideId");
          });
        });
      });

      // Update route to dropoff
      var dropoff = acceptedRideData!['dropoff_location'];
      if (dropoff != null &&
          dropoff['latitude'] != null &&
          dropoff['longitude'] != null) {
        LatLng dropoffLatLng = LatLng(
          dropoff['latitude'] as double,
          dropoff['longitude'] as double,
        );
        await _drawPolyLineToDropoff(pickupLatLng, dropoffLatLng);
      }

      Fluttertoast.showToast(
        msg: "Arrived at pickup location!",
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                "Arrived at Pickup",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Georgia',
                ),
              ),
              content: const Text(
                "You have arrived at the pickup location. Would you like to start the ride?",
                style: TextStyle(fontSize: 16),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    "Wait",
                    style: TextStyle(color: Colors.teal),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _startRide();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "Start Ride",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      }
    } catch (e) {
      print("Error marking arrival at pickup: $e");
      Fluttertoast.showToast(msg: "Failed to mark arrival: $e");
    }
  }

  Future<List<LatLng>?> _getRouteBetweenPoints(
    PointLatLng start,
    PointLatLng end, {
    int retries = 3,
  }) async {
    PolylinePoints polylinePoints = PolylinePoints();
    int attempt = 0;
    while (attempt < retries) {
      try {
        PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
          'AIzaSyDEYvd3hABmVTa6wUY-oL3S9t2C2Hu35lE',
          start,
          end,
          travelMode: TravelMode.driving,
        );

        if (result.points.isNotEmpty) {
          List<LatLng> polylineCoordinates = result.points
              .map((point) => LatLng(point.latitude, point.longitude))
              .toList();
          print("Route fetched with ${polylineCoordinates.length} points");
          return polylineCoordinates;
        } else {
          print("No route points returned on attempt ${attempt + 1}");
        }
      } catch (e) {
        print("Error fetching route on attempt ${attempt + 1}: $e");
      }
      attempt++;
      if (attempt < retries) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }
    Fluttertoast.showToast(
      msg: "Failed to fetch route after $retries attempts",
    );
    return null;
  }

  Future<void> _updateRouteToDropoff() async {
    if (acceptedRideId == null ||
        acceptedRideData == null ||
        rideStatus != RideStatus.started) {
      print("No ride to update route or ride not started");
      Fluttertoast.showToast(msg: "No ride to update route");
      return;
    }

    if (driverCurrentPosition == null) {
      try {
        driverCurrentPosition = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        await _updateDriverMarker(driverCurrentPosition!);
      } catch (e) {
        print("Error fetching driver position: $e");
        Fluttertoast.showToast(
          msg: "Unable to update route: Driver position unavailable",
        );
        return;
      }
    }

    var dropoff = acceptedRideData!['dropoff_location'];
    if (dropoff == null ||
        dropoff['latitude'] == null ||
        dropoff['longitude'] == null) {
      print("Invalid dropoff location: $dropoff");
      Fluttertoast.showToast(
        msg: "Unable to update route: Invalid dropoff location",
      );
      return;
    }

    LatLng dropoffLatLng = LatLng(
      dropoff['latitude'] as double,
      dropoff['longitude'] as double,
    );

    // Check if cached route is still valid
    if (_lastRouteCoordinates != null &&
        Geolocator.distanceBetween(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
              _lastRouteCoordinates!.first.latitude,
              _lastRouteCoordinates!.first.longitude,
            ) <
            50) {
      setState(() {
        _polyLineSet.clear();
        _polyLineSet.add(
          Polyline(
            polylineId: const PolylineId('dropoffRoute'),
            color: Colors.green,
            points: _lastRouteCoordinates!,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
      });
      print("Using cached route to dropoff");
      return;
    }

    List<LatLng>? polylineCoordinates = await _getRouteBetweenPoints(
      PointLatLng(
        driverCurrentPosition!.latitude,
        driverCurrentPosition!.longitude,
      ),
      PointLatLng(dropoffLatLng.latitude, dropoffLatLng.longitude),
    );

    if (polylineCoordinates != null) {
      setState(() {
        _polyLineSet.clear();
        _polyLineSet.add(
          Polyline(
            polylineId: const PolylineId('dropoffRoute'),
            color: Colors.green,
            points: polylineCoordinates,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
        _lastRouteCoordinates = polylineCoordinates;
        print(
          "Manually updated polyline to dropoff with ${polylineCoordinates.length} points",
        );
      });

      LatLngBounds bounds = LatLngBounds(
        southwest: LatLng(
          driverCurrentPosition!.latitude < dropoffLatLng.latitude
              ? driverCurrentPosition!.latitude
              : dropoffLatLng.latitude,
          driverCurrentPosition!.longitude < dropoffLatLng.longitude
              ? driverCurrentPosition!.longitude
              : dropoffLatLng.longitude,
        ),
        northeast: LatLng(
          driverCurrentPosition!.latitude > dropoffLatLng.latitude
              ? driverCurrentPosition!.latitude
              : dropoffLatLng.latitude,
          driverCurrentPosition!.longitude > dropoffLatLng.longitude
              ? driverCurrentPosition!.longitude
              : dropoffLatLng.longitude,
        ),
      );

      if (newGoogleMapController != null) {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLngBounds(bounds, 50),
        );
        print("Map camera adjusted for manually updated dropoff route");
      }

      Fluttertoast.showToast(
        msg: "Route to drop-off updated successfully!",
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );
    }
  }

  void _startLocationUpdates() {
    _routeUpdateTimer?.cancel();
    if (isDriverActive) {
      _routeUpdateTimer = Timer.periodic(const Duration(seconds: 10), (
      
        timer,
      ) async {
       
        if (rideStatus == RideStatus.accepted &&
            !hasArrivedAtPickup &&
            driverCurrentPosition != null &&
            acceptedRideData != null) {
          var pickup = acceptedRideData!['pickup_location'];
          if (pickup != null &&
              pickup['latitude'] != null &&
              pickup['longitude'] != null) {
            LatLng pickupLatLng = LatLng(
              pickup['latitude'] as double,
              pickup['longitude'] as double,
            );

            double distance = Geolocator.distanceBetween(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
              pickupLatLng.latitude,
              pickupLatLng.longitude,
            );

            print(
              " TIMER CHECK - Distance to pickup: ${distance.toStringAsFixed(1)}m",
            );

            if (distance <= 200) {
              print(
                " TIMER TRIGGERED ARRIVAL! Distance: ${distance.toStringAsFixed(1)}m",
              );
              await _markArrivedAtPickup(pickupLatLng);
              return; 
            }
          }
        }

       
        if (rideStatus == RideStatus.started &&
            driverCurrentPosition != null &&
            acceptedRideData != null) {
          var dropoff = acceptedRideData!['dropoff_location'];
          if (dropoff != null &&
              dropoff['latitude'] != null &&
              dropoff['longitude'] != null) {
            LatLng dropoffLatLng = LatLng(
              dropoff['latitude'] as double,
              dropoff['longitude'] as double,
            );

            double distanceToDropoff = Geolocator.distanceBetween(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
              dropoffLatLng.latitude,
              dropoffLatLng.longitude,
            );

            print(
              "⏰ TIMER CHECK - Distance to dropoff: ${distanceToDropoff.toStringAsFixed(1)}m",
            );

            if (distanceToDropoff <= 200) {
              print(
                "🏁 TIMER TRIGGERED DROPOFF ARRIVAL! Distance: ${distanceToDropoff.toStringAsFixed(1)}m",
              );
              Fluttertoast.showToast(
                msg: "You've arrived at drop-off! Complete the trip.",
                backgroundColor: Colors.orange,
                textColor: Colors.white,
                toastLength: Toast.LENGTH_LONG,
              );

              // Update dropoff marker to show arrived
              BitmapDescriptor arrivedDropoffIcon = await _createMarkerIcon(
                arrivedMarkerIconUrl,
              );
              setState(() {
                _markers.removeWhere(
                  (m) => m.markerId == MarkerId('dropoff_$acceptedRideId'),
                );
                _markers.add(
                  Marker(
                    markerId: MarkerId('dropoff_$acceptedRideId'),
                    position: dropoffLatLng,
                    icon: arrivedDropoffIcon,
                    infoWindow: InfoWindow(
                      title: 'Drop-off Location (Arrived)',
                      snippet:
                          acceptedRideData!['dropoff_location']?['name'] ??
                          'Unknown',
                    ),
                  ),
                );
              });

              _showTripCompletionDialog();
              return; // Exit timer check after dropoff arrival
            }
          }
        }

        // Regular route updates
        if (rideStatus == RideStatus.accepted ||
            rideStatus == RideStatus.arrived) {
          var pickup = acceptedRideData?['pickup_location'];
          if (pickup != null &&
              pickup['latitude'] != null &&
              pickup['longitude'] != null) {
            await _drawPolyLineToPickup(
              LatLng(
                pickup['latitude'] as double,
                pickup['longitude'] as double,
              ),
            );
          }
        } else if (rideStatus == RideStatus.started) {
          await _updateRouteToDropoff();
        }
      });
    }

    streamSubscriptionPosition =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter:
                1, // Changed from 10 to 1 meter for more frequent updates
            timeLimit: Duration(seconds: 5), // Add time limit for updates
          ),
        ).listen((Position position) async {
          // DEBUG: Log every location update
          print(
            "📱 Location Update: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}",
          );
          print(
            "🔧 Driver Active: $isDriverActive, Geofire: $geofireInitialized, Selecting: $isSelectingNewLocation",
          );

          if (isDriverActive && geofireInitialized && !isSelectingNewLocation) {
            driverCurrentPosition = position;
            await _updateDriverMarker(position);
            if (geofireInitialized) {
              await Geofire.setLocation(
                currentUser!.uid,
                position.latitude,
                position.longitude,
              );
            }

            if ((rideStatus == RideStatus.accepted ||
                    rideStatus == RideStatus.arrived ||
                    rideStatus == RideStatus.started) &&
                acceptedRideId != null &&
                acceptedRideData != null) {
              var pickup = acceptedRideData!['pickup_location'];
              var dropoff = acceptedRideData!['dropoff_location'];
              if (pickup != null &&
                  pickup['latitude'] != null &&
                  pickup['longitude'] != null) {
                LatLng pickupLatLng = LatLng(
                  pickup['latitude'] as double,
                  pickup['longitude'] as double,
                );

                if (rideStatus == RideStatus.accepted && !hasArrivedAtPickup) {
                  double distance = Geolocator.distanceBetween(
                    position.latitude,
                    position.longitude,
                    pickupLatLng.latitude,
                    pickupLatLng.longitude,
                  );

                  // DEBUG: Print distance information (every update)
                  print(
                    "🚗 Driver Location: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}",
                  );
                  print(
                    "📍 Pickup Location: ${pickupLatLng.latitude.toStringAsFixed(6)}, ${pickupLatLng.longitude.toStringAsFixed(6)}",
                  );
                  print(
                    "📏 Distance to pickup: ${distance.toStringAsFixed(1)} meters",
                  );
                  print(
                    "🔄 Ride Status: $rideStatus, Arrived: $hasArrivedAtPickup",
                  );

                  // Increase threshold for easier testing (200 meters instead of 50)
                  if (distance <= 200) {
                    print(
                      "🎯 AUTOMATIC ARRIVAL TRIGGERED! Distance: ${distance.toStringAsFixed(1)}m <= 200m",
                    );
                    Fluttertoast.showToast(
                      msg:
                          "Auto-arrival triggered at ${distance.toStringAsFixed(1)}m",
                      backgroundColor: Colors.green,
                    );
                    await _markArrivedAtPickup(pickupLatLng);
                    if (dropoff != null &&
                        dropoff['latitude'] != null &&
                        dropoff['longitude'] != null) {
                      LatLng dropoffLatLng = LatLng(
                        dropoff['latitude'] as double,
                        dropoff['longitude'] as double,
                      );
                      // Add dropoff marker
                      BitmapDescriptor dropoffMarkerIcon =
                          await _createMarkerIcon(userMarkerIconUrl);
                      setState(() {
                        _markers.add(
                          Marker(
                            markerId: MarkerId('dropoff_$acceptedRideId'),
                            position: dropoffLatLng,
                            icon: dropoffMarkerIcon,
                            infoWindow: InfoWindow(
                              title: 'Drop-off Location',
                              snippet:
                                  acceptedRideData!['dropoff_location']?['name'] ??
                                  'Unknown',
                            ),
                          ),
                        );
                      });
                      // Draw route from pickup to dropoff
                      await _drawPolyLineToDropoff(pickupLatLng, dropoffLatLng);
                    }
                  } else {
                    await _drawPolyLineToPickup(pickupLatLng);

                    if (newGoogleMapController != null) {
                      LatLngBounds bounds = LatLngBounds(
                        southwest: LatLng(
                          position.latitude < pickupLatLng.latitude
                              ? position.latitude
                              : pickupLatLng.latitude,
                          position.longitude < pickupLatLng.longitude
                              ? position.longitude
                              : pickupLatLng.longitude,
                        ),
                        northeast: LatLng(
                          position.latitude > pickupLatLng.latitude
                              ? position.latitude
                              : pickupLatLng.latitude,
                          position.longitude > pickupLatLng.longitude
                              ? position.longitude
                              : pickupLatLng.longitude,
                        ),
                      );
                      await newGoogleMapController!.animateCamera(
                        CameraUpdate.newLatLngBounds(bounds, 50),
                      );
                      print(
                        "Camera updated for position: ${position.latitude}, ${position.longitude}",
                      );
                    }
                  }
                } else if (rideStatus == RideStatus.started &&
                    dropoff != null &&
                    dropoff['latitude'] != null &&
                    dropoff['longitude'] != null) {
                  // CHECK FOR ARRIVAL AT DROP-OFF LOCATION
                  LatLng dropoffLatLng = LatLng(
                    dropoff['latitude'] as double,
                    dropoff['longitude'] as double,
                  );

                  double distanceToDropoff = Geolocator.distanceBetween(
                    position.latitude,
                    position.longitude,
                    dropoffLatLng.latitude,
                    dropoffLatLng.longitude,
                  );

                  // DEBUG: Print distance to dropoff
                  print(
                    "🚗 Driver Location: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}",
                  );
                  print(
                    "🏁 Dropoff Location: ${dropoffLatLng.latitude.toStringAsFixed(6)}, ${dropoffLatLng.longitude.toStringAsFixed(6)}",
                  );
                  print(
                    "📏 Distance to dropoff: ${distanceToDropoff.toStringAsFixed(1)} meters",
                  );
                  print("🔄 Ride Status: $rideStatus (STARTED)");

                  // Check if driver is within 200 meters of dropoff location
                  if (distanceToDropoff <= 200) {
                    print(
                      "🏁 DROPOFF ARRIVAL DETECTED! Distance: ${distanceToDropoff.toStringAsFixed(1)}m <= 200m",
                    );
                    Fluttertoast.showToast(
                      msg: "You've arrived at drop-off! Complete the trip.",
                      backgroundColor: Colors.orange,
                      textColor: Colors.white,
                      toastLength: Toast.LENGTH_LONG,
                    );

                    // Update the dropoff marker to show "arrived" status
                    BitmapDescriptor arrivedDropoffIcon =
                        await _createMarkerIcon(arrivedMarkerIconUrl);
                    setState(() {
                      _markers.removeWhere(
                        (m) =>
                            m.markerId == MarkerId('dropoff_$acceptedRideId'),
                      );
                      _markers.add(
                        Marker(
                          markerId: MarkerId('dropoff_$acceptedRideId'),
                          position: dropoffLatLng,
                          icon: arrivedDropoffIcon,
                          infoWindow: InfoWindow(
                            title: 'Drop-off Location (Arrived)',
                            snippet:
                                acceptedRideData!['dropoff_location']?['name'] ??
                                'Unknown',
                          ),
                        ),
                      );
                    });

                    // Show completion dialog or update UI to show "Complete Trip" button prominently
                    _showTripCompletionDialog();
                  }
                } else if ((rideStatus == RideStatus.arrived ||
                        rideStatus == RideStatus.started) &&
                    dropoff != null &&
                    dropoff['latitude'] != null &&
                    dropoff['longitude'] != null) {
                  LatLng dropoffLatLng = LatLng(
                    dropoff['latitude'] as double,
                    dropoff['longitude'] as double,
                  );

                  BitmapDescriptor dropoffMarkerIcon = await _createMarkerIcon(
                    userMarkerIconUrl,
                  );
                  setState(() {
                    _markers.add(
                      Marker(
                        markerId: MarkerId('dropoff_$acceptedRideId'),
                        position: dropoffLatLng,
                        icon: dropoffMarkerIcon,
                        infoWindow: InfoWindow(
                          title: 'Drop-off Location',
                          snippet:
                              acceptedRideData!['dropoff_location']?['name'] ??
                              'Unknown',
                        ),
                      ),
                    );
                  });

                  await _drawPolyLineToDropoff(pickupLatLng, dropoffLatLng);

                  if (newGoogleMapController != null) {
                    LatLngBounds bounds = LatLngBounds(
                      southwest: LatLng(
                        position.latitude < dropoffLatLng.latitude
                            ? position.latitude
                            : dropoffLatLng.latitude,
                        position.longitude < dropoffLatLng.longitude
                            ? position.longitude
                            : dropoffLatLng.longitude,
                      ),
                      northeast: LatLng(
                        position.latitude > dropoffLatLng.latitude
                            ? position.latitude
                            : dropoffLatLng.latitude,
                        position.longitude > dropoffLatLng.longitude
                            ? position.longitude
                            : dropoffLatLng.longitude,
                      ),
                    );
                    await newGoogleMapController!.animateCamera(
                      CameraUpdate.newLatLngBounds(bounds, 50),
                    );
                    print(
                      "Camera updated for drop-off route: ${position.latitude}, ${position.longitude}",
                    );
                  }
                }
              }
            } else if (acceptedRideId == null) {
              newGoogleMapController?.animateCamera(
                CameraUpdate.newLatLng(
                  LatLng(position.latitude, position.longitude),
                ),
              );
            }
          }
        });
  }

  void _stopLocationUpdates() {
    _routeUpdateTimer?.cancel();
    _routeUpdateTimer = null;
    streamSubscriptionPosition?.cancel();
    streamSubscriptionPosition = null;
    _lastRouteCoordinates = null;
  }

  Future<void> _listenToRideRequests() async {
    if (driverVehicleType == null) {
      print("Cannot listen to ride requests: driverVehicleType is null");
      Fluttertoast.showToast(msg: "Driver vehicle type not set");
      return;
    }
    print(
      "Listening to ride requests for vehicle_type: ${driverVehicleType!.toLowerCase()}",
    );
    _rideRequestsSubscription = FirebaseFirestore.instance
        .collection('all_ride_requests')
        .where('status', isEqualTo: 'requested')
        .where('driver_id', isNull: true)
        .where('vehicle_type', isEqualTo: driverVehicleType!.toLowerCase())
        .snapshots()
        .listen(
          (QuerySnapshot snapshot) async {
            print(
              "Ride requests snapshot received: ${snapshot.docs.length} documents",
            );
            for (var doc in snapshot.docs) {
              print("Ride request data: ${doc.id} - ${doc.data()}");
            }
            rideRequests = snapshot.docs;
            await _updateRideRequestMarkers();
            setState(() {});
          },
          onError: (e) {
            print("Error listening to ride requests: $e");
            Fluttertoast.showToast(msg: "Error fetching ride requests: $e");
          },
        );
  }

  Future<void> _updateRideRequestMarkers() async {
    BitmapDescriptor userMarkerIcon = await _createMarkerIcon(
      userMarkerIconUrl,
    );
    Set<Marker> tempMarkers = {
      ..._markers.where(
        (m) =>
            m.markerId.value == 'driverLocation' ||
            m.markerId.value.startsWith('pickup_') ||
            m.markerId.value == 'newLocation' ||
            m.markerId.value.startsWith('dropoff_'),
      ),
    };

    for (var doc in rideRequests) {
      var data = doc.data() as Map<String, dynamic>;
      var pickup = data['pickup_location'];
      print("Processing ride request: ${doc.id}, pickup: $pickup");
      if (pickup != null &&
          pickup['latitude'] != null &&
          pickup['longitude'] != null) {
        LatLng pickupLatLng = LatLng(
          pickup['latitude'] as double,
          pickup['longitude'] as double,
        );

        tempMarkers.add(
          Marker(
            markerId: MarkerId(doc.id),
            position: pickupLatLng,
            icon: userMarkerIcon,
            infoWindow: InfoWindow(
              title: data['user_name'] ?? 'User',
              snippet:
                  'To: ${data['dropoff_location']?['name'] ?? 'Unknown'} - ${data['vehicle_type'] ?? 'Unknown'}',
            ),
            onTap: () {
              _showRideDetails(doc);
            },
          ),
        );
      } else {
        print("Invalid pickup location for ride request: ${doc.id}");
      }
    }

    setState(() {
      _markers = tempMarkers;
      print("Updated markers: ${_markers.length}");
    });
  }

  Future<BitmapDescriptor> _createMarkerIcon(String imageUrl) async {
    try {
      final http.Response response = await http.get(Uri.parse(imageUrl));
      if (response.statusCode == 200) {
        final Uint8List bytes = response.bodyBytes;
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 80,
          targetHeight: 80,
        );
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return BitmapDescriptor.fromBytes(data!.buffer.asUint8List());
      }
    } catch (e) {
      print("Error creating marker icon: $e");
    }
    return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
  }

  Future<void> _updateDriverMarker(Position position) async {
    try {
      if (position.latitude == null || position.longitude == null) {
        print("Error: Invalid position data - latitude or longitude is null");
        Fluttertoast.showToast(msg: "Invalid driver position data");
        return;
      }
      BitmapDescriptor markerIcon = await _createMarkerIcon(markerIconUrl);
      setState(() {
        _markers = {
          Marker(
            markerId: const MarkerId('driverLocation'),
            position: LatLng(position.latitude, position.longitude),
            icon: markerIcon,
            rotation: position.heading ?? 0,
            infoWindow: InfoWindow(
              title: 'Your Location',
              snippet: 'Vehicle: ${driverVehicleType ?? 'Unknown'}',
            ),
          ),
          ..._markers.where(
            (m) => m.markerId != const MarkerId('driverLocation'),
          ),
        };
        print(
          "Driver marker updated at: ${position.latitude}, ${position.longitude}",
        );
      });
    } catch (e, stackTrace) {
      print("Error in _updateDriverMarker: $e");
      print("Stack trace: $stackTrace");
      Fluttertoast.showToast(msg: "Failed to update driver marker: $e");
    }
  }

  Future<void> _drawPolyLineToPickup(LatLng pickupLatLng) async {
    if (driverCurrentPosition == null) {
      print("Driver current position is null");
      Fluttertoast.showToast(
        msg: "Unable to draw route: Driver position unavailable",
      );
      return;
    }
    if (newGoogleMapController == null) {
      print("Google Map controller is null");
      Fluttertoast.showToast(
        msg: "Unable to draw route: Map controller unavailable",
      );
      return;
    }

    // Check if cached route is still valid
    if (_lastRouteCoordinates != null &&
        Geolocator.distanceBetween(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
              _lastRouteCoordinates!.first.latitude,
              _lastRouteCoordinates!.first.longitude,
            ) <
            50) {
      setState(() {
        _polyLineSet.clear();
        _polyLineSet.add(
          Polyline(
            polylineId: const PolylineId('pickupRoute'),
            color: Colors.blue,
            points: _lastRouteCoordinates!,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
      });
      print("Using cached route to pickup");
      return;
    }

    List<LatLng>? polylineCoordinates = await _getRouteBetweenPoints(
      PointLatLng(
        driverCurrentPosition!.latitude,
        driverCurrentPosition!.longitude,
      ),
      PointLatLng(pickupLatLng.latitude, pickupLatLng.longitude),
    );

    if (polylineCoordinates != null) {
      setState(() {
        _polyLineSet.clear();
        _polyLineSet.add(
          Polyline(
            polylineId: const PolylineId('pickupRoute'),
            color: Colors.blue,
            points: polylineCoordinates,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
        _lastRouteCoordinates = polylineCoordinates;
        print("Polyline drawn with ${polylineCoordinates.length} points");
      });
    }
  }

  Future<void> _drawPolyLineToDropoff(
    LatLng pickupLatLng,
    LatLng dropoffLatLng,
  ) async {
    if (newGoogleMapController == null) {
      print("Google Map controller is null");
      Fluttertoast.showToast(
        msg: "Unable to draw route: Map controller unavailable",
      );
      return;
    }

    List<LatLng>? polylineCoordinates = await _getRouteBetweenPoints(
      PointLatLng(pickupLatLng.latitude, pickupLatLng.longitude),
      PointLatLng(dropoffLatLng.latitude, dropoffLatLng.longitude),
    );

    if (polylineCoordinates != null) {
      setState(() {
        _polyLineSet.clear();
        _polyLineSet.add(
          Polyline(
            polylineId: const PolylineId('dropoffRoute'),
            color: Colors.green,
            points: polylineCoordinates,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
        _lastRouteCoordinates = polylineCoordinates;
        print(
          "Dropoff polyline drawn with ${polylineCoordinates.length} points",
        );
      });

      LatLngBounds bounds = LatLngBounds(
        southwest: LatLng(
          pickupLatLng.latitude < dropoffLatLng.latitude
              ? pickupLatLng.latitude
              : dropoffLatLng.latitude,
          pickupLatLng.longitude < dropoffLatLng.longitude
              ? pickupLatLng.longitude
              : dropoffLatLng.longitude,
        ),
        northeast: LatLng(
          pickupLatLng.latitude > dropoffLatLng.latitude
              ? pickupLatLng.latitude
              : dropoffLatLng.latitude,
          pickupLatLng.longitude > dropoffLatLng.longitude
              ? pickupLatLng.longitude
              : dropoffLatLng.longitude,
        ),
      );

      await newGoogleMapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 50),
      );
      print("Map camera adjusted for pickup to dropoff route");
    }
  }

  Future<void> _acceptRide(String rideId, Map<String, dynamic> rideData) async {
    if (rideStatus != RideStatus.none) {
      print("Cannot accept ride: Current ride status is $rideStatus");
      Fluttertoast.showToast(
        msg: "Cannot accept new ride while another is active",
      );
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(rideId)
          .update({
            'status': 'accepted',
            'driver_id': currentUser!.uid,
            'driver_vehicle_type': driverVehicleType,
            'accepted_at': FieldValue.serverTimestamp(),
          });

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({
            'acceptedRide': {'rideId': rideId, 'rideData': rideData},
          });

      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      setState(() {
        acceptedRideId = rideId;
        acceptedRideData = rideData;
        rideStatus = RideStatus.accepted;
        hasArrivedAtPickup = false;
        rideRequests.removeWhere((doc) => doc.id == rideId);
        _markers.removeWhere((m) => m.markerId == MarkerId(rideId));
        rideRequestsContainerHeight = 0;
        print("Ride $rideId accepted, status set to: $rideStatus");
      });

      // Start monitoring the accepted ride for cancellations
      _startMonitoringAcceptedRide();

      var pickup = rideData['pickup_location'];
      if (pickup == null ||
          pickup['latitude'] == null ||
          pickup['longitude'] == null) {
        print("Invalid pickup location: $pickup");
        Fluttertoast.showToast(
          msg: "Unable to update map: Invalid pickup location",
        );
        return;
      }

      LatLng pickupLatLng = LatLng(
        pickup['latitude'] as double,
        pickup['longitude'] as double,
      );

      if (driverCurrentPosition == null) {
        try {
          print("Fetching driver position...");
          Position pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          );
          driverCurrentPosition = pos;
          await _updateDriverMarker(pos);
          print("Driver position updated: ${pos.latitude}, ${pos.longitude}");
        } catch (e) {
          print("Error fetching driver position: $e");
          Fluttertoast.showToast(
            msg: "Unable to update map: Driver position unavailable",
          );
          return;
        }
      }

      if (newGoogleMapController == null) {
        print("Waiting for map controller...");
        try {
          newGoogleMapController = await _controllerGoogleMap.future.timeout(
            const Duration(seconds: 5),
            onTimeout: () {
              throw TimeoutException("Map controller not initialized in time");
            },
          );
          print("Map controller initialized");
        } catch (e) {
          print("Error initializing map controller: $e");
          Fluttertoast.showToast(
            msg: "Unable to update map: Map controller unavailable",
          );
          return;
        }
      }

      BitmapDescriptor pickupMarkerIcon = await _createMarkerIcon(
        userMarkerIconUrl,
      );
      setState(() {
        _markers.add(
          Marker(
            markerId: MarkerId('pickup_$rideId'),
            position: pickupLatLng,
            icon: pickupMarkerIcon,
            infoWindow: InfoWindow(
              title: 'Pickup Location',
              snippet: rideData['pickup_location']?['name'] ?? 'Unknown',
            ),
          ),
        );
        print(
          "Pickup marker added at: ${pickupLatLng.latitude}, ${pickupLatLng.longitude}",
        );
      });

      await _drawPolyLineToPickup(pickupLatLng);

      LatLngBounds bounds = LatLngBounds(
        southwest: LatLng(
          driverCurrentPosition!.latitude < pickupLatLng.latitude
              ? driverCurrentPosition!.latitude
              : pickupLatLng.latitude,
          driverCurrentPosition!.longitude < pickupLatLng.longitude
              ? driverCurrentPosition!.longitude
              : pickupLatLng.longitude,
        ),
        northeast: LatLng(
          driverCurrentPosition!.latitude > pickupLatLng.latitude
              ? driverCurrentPosition!.latitude
              : pickupLatLng.latitude,
          driverCurrentPosition!.longitude > pickupLatLng.longitude
              ? driverCurrentPosition!.longitude
              : pickupLatLng.longitude,
        ),
      );

      try {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLngBounds(bounds, 50),
        );
        print("Map camera adjusted to show driver and pickup location");
      } catch (e) {
        print("Error adjusting map camera: $e");
        Fluttertoast.showToast(msg: "Failed to adjust map view: $e");
        return;
      }

      Fluttertoast.showToast(msg: "Ride accepted successfully!");
    } catch (e, stackTrace) {
      print("Error accepting ride: $e");
      print("Stack trace: $stackTrace");
      Fluttertoast.showToast(msg: "Failed to accept ride: $e");
    }
  }

  void _startMonitoringAcceptedRide() {
    if (acceptedRideId == null) {
      print("Cannot start monitoring: No accepted ride ID");
      return;
    }

    _stopMonitoringAcceptedRide(); // Stop any existing subscription

    print(
      "DRIVER: Starting to monitor ride $acceptedRideId for status changes",
    );
    _acceptedRideSubscription = FirebaseFirestore.instance
        .collection('all_ride_requests')
        .doc(acceptedRideId)
        .snapshots()
        .listen(
          (snapshot) async {
            if (!snapshot.exists) {
              print("DRIVER: Ride document no longer exists");
              await _handleRideCancellation();
              return;
            }

            String status = snapshot.data()?['status'] ?? 'unknown';
            print("DRIVER: Ride status changed to: $status");

            if (status == 'cancelled') {
              print("DRIVER: Ride was cancelled by customer");
              await _handleRideCancellation();
            }
          },
          onError: (error) {
            print("DRIVER: Error monitoring ride status: $error");
          },
        );
  }

  void _stopMonitoringAcceptedRide() {
    _acceptedRideSubscription?.cancel();
    _acceptedRideSubscription = null;
    print("DRIVER: Stopped monitoring accepted ride");
  }

  Future<void> _handleRideCancellation() async {
    print("DRIVER: Handling ride cancellation");

    if (mounted) {
      Fluttertoast.showToast(
        msg: "Ride was cancelled by customer",
        backgroundColor: Colors.orange,
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG,
      );
    }

    // Reset driver state
    setState(() {
      _markers.removeWhere(
        (m) =>
            m.markerId == MarkerId('pickup_$acceptedRideId') ||
            m.markerId == MarkerId('dropoff_$acceptedRideId'),
      );
      _polyLineSet.clear();
      _lastRouteCoordinates = null;
      acceptedRideId = null;
      acceptedRideData = null;
      rideStatus = RideStatus.none;
      hasArrivedAtPickup = false;
      print("DRIVER: State reset after ride cancellation");
    });

    // Stop monitoring
    _stopMonitoringAcceptedRide();

    // Clear accepted ride from driver document
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({'acceptedRide': FieldValue.delete()});
      print("DRIVER: Cleared acceptedRide from driver document");
    } catch (e) {
      print("DRIVER: Error clearing acceptedRide: $e");
    }

    // Update map view back to driver location
    if (driverCurrentPosition != null && newGoogleMapController != null) {
      await newGoogleMapController!.animateCamera(
        CameraUpdate.newLatLng(
          LatLng(
            driverCurrentPosition!.latitude,
            driverCurrentPosition!.longitude,
          ),
        ),
      );
      print("DRIVER: Map camera adjusted to driver's current position");
    }

    // Refresh available ride requests
    await _updateRideRequestMarkers();
  }

  Future<void> _startRide() async {
    if (acceptedRideId == null ||
        acceptedRideData == null ||
        rideStatus != RideStatus.arrived) {
      print(
        "DRIVER: Cannot start ride: No ride, no data, or invalid status ($rideStatus)",
      );
      Fluttertoast.showToast(msg: "Cannot start ride: Invalid state");
      return;
    }

    setState(() => isLoading = true);
    try {
      print(
        "DRIVER: Starting ride $acceptedRideId - updating Firestore status to 'started'",
      );
      await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(acceptedRideId)
          .update({
            'status': 'started',
            'started_at': FieldValue.serverTimestamp(),
          });

      setState(() {
        rideStatus = RideStatus.started;
        print(
          "DRIVER: Ride $acceptedRideId started, local status set to: $rideStatus",
        );
      });

      // Verify the update was successful
      final docSnapshot = await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(acceptedRideId)
          .get();

      if (docSnapshot.exists) {
        String firestoreStatus = docSnapshot.data()?['status'] ?? 'unknown';
        print(
          "DRIVER: Firestore status verification - current status: $firestoreStatus",
        );
      }

      var pickup = acceptedRideData!['pickup_location'];
      var dropoff = acceptedRideData!['dropoff_location'];
      if (pickup != null &&
          pickup['latitude'] != null &&
          pickup['longitude'] != null &&
          dropoff != null &&
          dropoff['latitude'] != null &&
          dropoff['longitude'] != null) {
        LatLng pickupLatLng = LatLng(
          pickup['latitude'] as double,
          pickup['longitude'] as double,
        );
        LatLng dropoffLatLng = LatLng(
          dropoff['latitude'] as double,
          dropoff['longitude'] as double,
        );

        BitmapDescriptor dropoffMarkerIcon = await _createMarkerIcon(
          userMarkerIconUrl,
        );
        setState(() {
          _markers.add(
            Marker(
              markerId: MarkerId('dropoff_$acceptedRideId'),
              position: dropoffLatLng,
              icon: dropoffMarkerIcon,
              infoWindow: InfoWindow(
                title: 'Drop-off Location',
                snippet:
                    acceptedRideData!['dropoff_location']?['name'] ?? 'Unknown',
              ),
            ),
          );
        });

        await _updateRouteToDropoff();
      } else {
        print(
          "Invalid pickup or dropoff location: pickup=$pickup, dropoff=$dropoff",
        );
        Fluttertoast.showToast(msg: "Invalid location data");
      }

      Fluttertoast.showToast(msg: "Ride started successfully!");
    } catch (e) {
      print("Error starting ride: $e");
      Fluttertoast.showToast(msg: "Failed to start ride: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _cancelRide() async {
    if (acceptedRideId == null ||
        ![
          RideStatus.accepted,
          RideStatus.arrived,
          RideStatus.started,
        ].contains(rideStatus)) {
      print("Cannot cancel ride: No ride or invalid status ($rideStatus)");
      return;
    }

    // Show confirmation dialog
    bool? shouldCancel = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Cancel Ride"),
          content: Text(
            rideStatus == RideStatus.started
                ? "Are you sure you want to cancel this ride? The trip has already started."
                : "Are you sure you want to cancel this ride?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text("No"),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text("Yes", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (shouldCancel != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(acceptedRideId)
          .update({
            'status': 'cancelled',
            'driver_id': null,
            'driver_vehicle_type': null,
            'accepted_at': null,
            'started_at': null,
            'pickup_arrived_at': null,
          });

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({'acceptedRide': FieldValue.delete()});

      setState(() {
        _markers.removeWhere(
          (m) =>
              m.markerId == MarkerId('pickup_$acceptedRideId') ||
              m.markerId == MarkerId('dropoff_$acceptedRideId'),
        );
        _polyLineSet.clear();
        _lastRouteCoordinates = null;
        acceptedRideId = null;
        acceptedRideData = null;
        rideStatus = RideStatus.none;
        hasArrivedAtPickup = false;
        print("Ride $acceptedRideId cancelled, status reset");
      });

      // Stop monitoring the cancelled ride
      _stopMonitoringAcceptedRide();

      await _updateRideRequestMarkers();

      if (driverCurrentPosition != null && newGoogleMapController != null) {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLng(
            LatLng(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
            ),
          ),
        );
        print("Map camera adjusted to driver's current position");
      }

      Fluttertoast.showToast(msg: "Ride cancelled successfully!");
    } catch (e, stackTrace) {
      print("Error cancelling ride: $e");
      print("Stack trace: $stackTrace");
      Fluttertoast.showToast(msg: "Failed to cancel ride: $e");
    }
  }

  void _showRideDetails(DocumentSnapshot rideDoc) {
    var data = rideDoc.data() as Map<String, dynamic>;
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Ride Request",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Georgia',
                ),
              ),
              const SizedBox(height: 10),
              Text("User: ${data['user_name'] ?? 'Unknown'}"),
              Text("Pickup: ${data['pickup_location']?['name'] ?? 'Unknown'}"),
              Text(
                "Drop-off: ${data['dropoff_location']?['name'] ?? 'Unknown'}",
              ),
              Text("Vehicle Type: ${data['vehicle_type'] ?? 'Unknown'}"),
              Text("Fare: LKR ${data['fare_amount'] ?? 'N/A'}"),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  _acceptRide(rideDoc.id, data);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  "Accept Ride",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAcceptedRideDetails() {
    if (acceptedRideData == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF2E7D32),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions_car,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          "Active Trip",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),

                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Trip Details Card
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F8E9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF2E7D32).withOpacity(0.3),
                            ),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Trip Details',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2E7D32),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildDetailRow(
                                Icons.person,
                                "Customer",
                                acceptedRideData!['user_name'] ?? 'Unknown',
                              ),
                              _buildDetailRow(
                                Icons.location_on,
                                "Pickup",
                                acceptedRideData!['pickup_location']?['name'] ??
                                    'Unknown',
                              ),
                              _buildDetailRow(
                                Icons.flag,
                                "Drop-off",
                                acceptedRideData!['dropoff_location']?['name'] ??
                                    'Unknown',
                              ),
                              _buildDetailRow(
                                Icons.directions_car,
                                "Vehicle Type",
                                acceptedRideData!['vehicle_type'] ?? 'Unknown',
                              ),
                              _buildDetailRow(
                                Icons.attach_money,
                                "Fare",
                                "LKR ${acceptedRideData!['fare_amount'] ?? 'N/A'}",
                              ),
                              _buildDetailRow(
                                Icons.check_circle,
                                "Status",
                                rideStatus == RideStatus.arrived
                                    ? 'Arrived at Pickup'
                                    : rideStatus
                                          .toString()
                                          .split('.')
                                          .last
                                          .toUpperCase(),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Trip Status Section
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF81C784),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline,
                                    color: Color(0xFF2E7D32),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Trip Status',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2E7D32),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _mapRideStatusToString(rideStatus),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline,
                                    color: Color(0xFF2E7D32),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Chat available via floating button',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Action Buttons
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (rideStatus == RideStatus.arrived)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _startRide();
                            },
                            icon: const Icon(Icons.play_arrow),
                            label: const Text("Start Ride"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4CAF50),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      if (rideStatus == RideStatus.arrived)
                        const SizedBox(width: 12),
                      if (rideStatus == RideStatus.started)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _updateRouteToDropoff();
                            },
                            icon: const Icon(Icons.navigation),
                            label: const Text("Update Route"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2196F3),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      if (rideStatus == RideStatus.started)
                        const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _cancelRide();
                          },
                          icon: const Icon(Icons.cancel),
                          label: const Text("Cancel Ride"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF2E7D32), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade600,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _mapRideStatusToString(RideStatus status) {
    switch (status) {
      case RideStatus.accepted:
        return 'accepted';
      case RideStatus.arrived:
        return 'arrived';
      case RideStatus.started:
        return 'started';
      case RideStatus.completed:
        return 'completed';
      case RideStatus.cancelled:
        return 'cancelled';
      default:
        return 'pending';
    }
  }

  void _showRideRequestsContainer() {
    setState(() {
      rideRequestsContainerHeight = rideRequestsContainerHeight > 0 ? 0 : 350;
      print(
        "Toggling ride requests container with ${rideRequests.length} requests",
      );
    });
  }

  Future<void> _logout() async {
    setState(() => isLoading = true);
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      print("Error logging out: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Logout failed: $e")));
      }
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _navigateToLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  void _toggleSelectNewLocation() {
    if (isSelectingNewLocation) {
      setState(() {
        isSelectingNewLocation = false;
        newSelectedLocation = null;
        _markers.removeWhere((m) => m.markerId.value == 'newLocation');
        Fluttertoast.showToast(msg: "Location selection cancelled");
      });
    } else {
      _showManualLocationDialog();
    }
  }

  void _showManualLocationDialog() {
    TextEditingController latController = TextEditingController();
    TextEditingController lngController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Set Manual Location"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: latController,
                decoration: const InputDecoration(labelText: "Latitude"),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: lngController,
                decoration: const InputDecoration(labelText: "Longitude"),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              const Text("Or tap on the map to select a location"),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  isSelectingNewLocation = true;
                  Fluttertoast.showToast(
                    msg: "Tap on the map to select a new location",
                    toastLength: Toast.LENGTH_LONG,
                  );
                });
              },
              child: const Text("Select on Map"),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                double? lat = double.tryParse(latController.text);
                double? lng = double.tryParse(lngController.text);
                if (lat != null &&
                    lng != null &&
                    lat >= -90 &&
                    lat <= 90 &&
                    lng >= -180 &&
                    lng <= 180) {
                  Navigator.pop(context);
                  _updateDriverLocation(LatLng(lat, lng));
                } else {
                  Fluttertoast.showToast(msg: "Invalid latitude or longitude");
                }
              },
              child: const Text("Confirm"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _updateDriverLocation(LatLng newLocation) async {
    if (!isDriverActive) {
      Fluttertoast.showToast(msg: "You must be online to change location");
      return;
    }

    setState(() => isLoading = true);
    try {
      if (geofireInitialized) {
        await Geofire.setLocation(
          currentUser!.uid,
          newLocation.latitude,
          newLocation.longitude,
        );
        print(
          "GeoFire location updated to: ${newLocation.latitude}, ${newLocation.longitude}",
        );
      }

      driverCurrentPosition = Position(
        latitude: newLocation.latitude,
        longitude: newLocation.longitude,
        timestamp: DateTime.now(),
        accuracy: 0.0,
        altitude: 0.0,
        heading: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
      );

      await _updateDriverMarker(driverCurrentPosition!);

      if (newGoogleMapController != null) {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLng(newLocation),
        );
      }

      if (acceptedRideId != null && acceptedRideData != null) {
        var pickup = acceptedRideData!['pickup_location'];
        if (pickup != null &&
            pickup['latitude'] != null &&
            pickup['longitude'] != null) {
          LatLng pickupLatLng = LatLng(
            pickup['latitude'] as double,
            pickup['longitude'] as double,
          );
          double distance = Geolocator.distanceBetween(
            newLocation.latitude,
            newLocation.longitude,
            pickupLatLng.latitude,
            pickupLatLng.longitude,
          );
          if (distance <= 50 &&
              rideStatus == RideStatus.accepted &&
              !hasArrivedAtPickup) {
            await _markArrivedAtPickup(pickupLatLng);
            var dropoff = acceptedRideData!['dropoff_location'];
            if (dropoff != null &&
                dropoff['latitude'] != null &&
                dropoff['longitude'] != null) {
              LatLng dropoffLatLng = LatLng(
                dropoff['latitude'] as double,
                dropoff['longitude'] as double,
              );
              await _drawPolyLineToDropoff(pickupLatLng, dropoffLatLng);
            }
          } else if (rideStatus == RideStatus.accepted ||
              rideStatus == RideStatus.arrived) {
            await _drawPolyLineToPickup(pickupLatLng);
          } else if (rideStatus == RideStatus.started) {
            var dropoff = acceptedRideData!['dropoff_location'];
            if (dropoff != null &&
                dropoff['latitude'] != null &&
                dropoff['longitude'] != null) {
              LatLng dropoffLatLng = LatLng(
                dropoff['latitude'] as double,
                dropoff['longitude'] as double,
              );
              await _updateRouteToDropoff();
            }
          }
        }
      }

      Fluttertoast.showToast(msg: "Location updated successfully");
    } catch (e) {
      print("Error updating driver location: $e");
      Fluttertoast.showToast(msg: "Failed to update location: $e");
    } finally {
      setState(() {
        isSelectingNewLocation = false;
        newSelectedLocation = null;
        _markers.removeWhere((m) => m.markerId.value == 'newLocation');
        isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _stopLocationUpdates();
    _statusSubscription?.cancel();
    _rideRequestsSubscription?.cancel();
    _stopMonitoringAcceptedRide();
    newGoogleMapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        GoogleMap(
          padding: EdgeInsets.only(
            top: 40,
            bottom: acceptedRideId != null ? 100 : rideRequestsContainerHeight,
          ),
          mapType: MapType.normal,
          myLocationButtonEnabled: true,
          zoomGesturesEnabled: true,
          zoomControlsEnabled: true,
          initialCameraPosition: _kGooglePlex,
          markers: _markers,
          polylines: _polyLineSet,
          onMapCreated: (GoogleMapController controller) {
            _controllerGoogleMap.complete(controller);
            newGoogleMapController = controller;
            if (driverCurrentPosition != null) {
              _updateDriverMarker(driverCurrentPosition!);
            }
            print("Google Map created");
          },
          onTap: (LatLng position) async {
            if (isSelectingNewLocation) {
              setState(() {
                newSelectedLocation = position;
                _markers.removeWhere((m) => m.markerId.value == 'newLocation');
                _createMarkerIcon(newLocationMarkerIconUrl).then((markerIcon) {
                  setState(() {
                    _markers.add(
                      Marker(
                        markerId: const MarkerId('newLocation'),
                        position: position,
                        icon: markerIcon,
                        infoWindow: const InfoWindow(
                          title: 'New Location',
                          snippet: 'Selected new driver location',
                        ),
                      ),
                    );
                  });
                });
              });
              print(
                "New location selected at: ${position.latitude}, ${position.longitude}",
              );
            }
          },
        ),

        if (!isDriverActive)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF825A3D).withOpacity(0.7), // Main page brown
                    const Color(
                      0xFFB77B57,
                    ).withOpacity(0.8), // Main page button color
                  ],
                ),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(30),
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF5E1), // Main page background
                    borderRadius: BorderRadius.circular(
                      28,
                    ), // Main page border radius
                    border: Border.all(
                      color: const Color(
                        0xFFC97C5D,
                      ).withOpacity(0.3), // Main page icon color
                      width: 2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(
                          165,
                          42,
                          42,
                          0.2,
                        ), // Main page shadow
                        blurRadius: 18,
                        offset: Offset(0, -6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.pets,
                        size: 60,
                        color: Color(0xFF825A3D), // Main page text color
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        "You're taking a paws break! 🐾",
                        style: TextStyle(
                          color: Color(0xFF825A3D), // Main page text color
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Times New Roman', // Main page font
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Go online to start helping furry friends get around safely! 🚗✨",
                        style: TextStyle(
                          color: const Color(
                            0xFF825A3D,
                          ).withOpacity(0.8), // Main page text color
                          fontSize: 16,
                          fontFamily: 'Times New Roman', // Main page font
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        Positioned(
          top: 40,
          left: 16,
          child: Container(
            decoration: BoxDecoration(
              color: isDriverActive
                  ? const Color(0xFF4CAF50) // Success green for online
                  : const Color(0xFFB77B57), // Main page button color
              borderRadius: BorderRadius.circular(
                18,
              ), // Main page border radius
              border: Border.all(
                color: const Color(
                  0xFFC97C5D,
                ).withOpacity(0.3), // Main page icon color
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(165, 42, 42, 0.2), // Main page shadow
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () {
                      if (isDriverActive) {
                        _goOffline();
                      } else {
                        _goOnline();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ), // Main page padding
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    18,
                  ), // Main page border radius
                ),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Color(
                          0xFFFFF5E1,
                        ), // Main page background as indicator color
                        strokeWidth: 2,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isDriverActive
                              ? Icons.pause_circle
                              : Icons.play_circle,
                          color: const Color(
                            0xFFFFF5E1,
                          ), // Main page background color
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          statusText,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(
                              0xFFFFF5E1,
                            ), // Main page background color
                            fontFamily: 'Times New Roman', // Main page font
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),

        Positioned(
          top: 40,
          right: 16,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFD32F2F), // Red for logout
              borderRadius: BorderRadius.circular(
                18,
              ), // Main page border radius
              border: Border.all(
                color: const Color(
                  0xFFC97C5D,
                ).withOpacity(0.3), // Main page icon color
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(165, 42, 42, 0.2), // Main page shadow
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: isLoading ? null : _logout,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ), // Main page padding
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    18,
                  ), // Main page border radius
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.logout,
                    color: Color(0xFFFFF5E1), // Main page background color
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    "Logout",
                    style: TextStyle(
                      color: Color(0xFFFFF5E1), // Main page background color
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Times New Roman', // Main page font
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Positioned(
          top: 100,
          left: 16,
          child: Row(
            children: [
              if (isDriverActive && acceptedRideId == null)
                Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: rideRequests.isNotEmpty
                            ? const Color(0xFFB77B57) // Main page button color
                            : const Color(
                                0xFFB77B57,
                              ).withOpacity(0.7), // Dimmed when no requests
                        borderRadius: BorderRadius.circular(
                          18,
                        ), // Main page border radius
                        border: Border.all(
                          color: rideRequests.isNotEmpty
                              ? const Color(0xFFC97C5D)
                              : const Color(
                                  0xFFC97C5D,
                                ).withOpacity(0.3), // Main page icon color
                          width: rideRequests.isNotEmpty
                              ? 3
                              : 2, // Thicker border when active
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: rideRequests.isNotEmpty
                                ? const Color(0xFF825A3D).withOpacity(
                                    0.4,
                                  ) // Stronger shadow when active
                                : const Color(
                                    0xFF825A3D,
                                  ).withOpacity(0.2), // Main page shadow
                            blurRadius: rideRequests.isNotEmpty
                                ? 12
                                : 8, // Larger blur when active
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _showRideRequestsContainer,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18, // Main page padding
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              18,
                            ), // Main page border radius
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.pets,
                              color: rideRequests.isNotEmpty
                                  ? const Color(0xFFFFF5E1)
                                  : const Color(0xFFFFF5E1).withOpacity(
                                      0.7,
                                    ), // Main page background color
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "Furry Ride Requests (${rideRequests.length}) 🐾",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: rideRequests.isNotEmpty
                                    ? const Color(0xFFFFF5E1)
                                    : const Color(0xFFFFF5E1).withOpacity(
                                        0.7,
                                      ), // Main page background color
                                fontFamily: 'Times New Roman', // Main page font
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Notification badge when there are requests
                    if (rideRequests.isNotEmpty)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFC97C5D),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFFFF5E1),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF825A3D).withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            rideRequests.length.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Times New Roman',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(width: 12),
              Container(
                decoration: BoxDecoration(
                  color: isSelectingNewLocation
                      ? const Color(0xFF9E9E9E) // Grey when selecting
                      : const Color(0xFF2196F3), // Blue when active
                  borderRadius: BorderRadius.circular(
                    18,
                  ), // Main page border radius
                  border: Border.all(
                    color: const Color(
                      0xFFC97C5D,
                    ).withOpacity(0.3), // Main page icon color
                    width: 2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(
                        165,
                        42,
                        42,
                        0.2,
                      ), // Main page shadow
                      blurRadius: 8,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : isSelectingNewLocation
                      ? null
                      : _toggleSelectNewLocation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18, // Main page padding
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        18,
                      ), // Main page border radius
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelectingNewLocation
                            ? Icons.location_searching
                            : Icons.location_on,
                        color: const Color(
                          0xFFFFF5E1,
                        ), // Main page background color
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isSelectingNewLocation
                            ? "Selecting Location..."
                            : "Change Location",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(
                            0xFFFFF5E1,
                          ), // Main page background color
                          fontFamily: 'Times New Roman', // Main page font
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        if (isSelectingNewLocation && newSelectedLocation != null)
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      isSelectingNewLocation = false;
                      newSelectedLocation = null;
                      _markers.removeWhere(
                        (m) => m.markerId.value == 'newLocation',
                      );
                    });
                    Fluttertoast.showToast(msg: "Location selection cancelled");
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    "Cancel",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (newSelectedLocation != null) {
                      _updateDriverLocation(newSelectedLocation!);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    "Confirm New Location",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          bottom: 0,
          left: 0,
          right: 0,
          height: rideRequestsContainerHeight,
          child: Material(
            color: Colors.transparent,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(28), // Main page border radius
              topRight: Radius.circular(28),
            ),
            elevation: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFFF5E1), // Main page background
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28), // Main page border radius
                  topRight: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(165, 42, 42, 0.2), // Main page shadow
                    blurRadius: 18,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20, // Main page padding
                      vertical: 12.0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.pets,
                              color: Color(0xFFC97C5D), // Main page icon color
                              size: 24,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Furry Friend Requests 🐾",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(
                                  0xFF825A3D,
                                ), // Main page text color
                                fontFamily: 'Times New Roman', // Main page font
                              ),
                            ),
                          ],
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFC97C5D,
                            ).withOpacity(0.1), // Main page icon color
                            borderRadius: BorderRadius.circular(
                              18,
                            ), // Main page border radius
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.close,
                              size: 20,
                              color: Color(0xFF825A3D), // Main page text color
                            ),
                            onPressed: () {
                              setState(() {
                                rideRequestsContainerHeight = 0;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 1,
                    color: const Color(
                      0xFFC97C5D,
                    ).withOpacity(0.3), // Main page icon color
                  ),
                  Expanded(
                    child: rideRequests.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.pets,
                                  size: 60,
                                  color: const Color(
                                    0xFFC97C5D,
                                  ).withOpacity(0.5), // Main page icon color
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  "No furry friends need rides right now! 🐾",
                                  style: TextStyle(
                                    color: const Color(
                                      0xFF825A3D,
                                    ).withOpacity(0.7), // Main page text color
                                    fontSize: 16,
                                    fontFamily:
                                        'Times New Roman', // Main page font
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: rideRequests.length,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemBuilder: (context, index) {
                              try {
                                var data =
                                    rideRequests[index].data()
                                        as Map<String, dynamic>?;
                                if (data == null) {
                                  print(
                                    "Error: rideRequests[$index] data is null",
                                  );
                                  return const ListTile(
                                    title: Text("Error: Invalid ride data"),
                                  );
                                }
                                return Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFB77B57,
                                      ).withOpacity(0.3),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFF825A3D,
                                        ).withOpacity(0.15),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFB77B57,
                                        ).withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.pets,
                                        color: Color(0xFFB77B57),
                                        size: 24,
                                      ),
                                    ),
                                    title: Text(
                                      data['user_name'] ?? 'Unknown Customer',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF825A3D),
                                        fontFamily: 'Times New Roman',
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.radio_button_checked,
                                              color: Color(0xFFB77B57),
                                              size: 14,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                "Pickup: ${data['pickup_location']?['name'] ?? 'Unknown'}",
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Color(0xFF825A3D),
                                                  fontFamily: 'Times New Roman',
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on,
                                              color: Color(0xFFC97C5D),
                                              size: 14,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                "Drop-off: ${data['dropoff_location']?['name'] ?? 'Unknown'}",
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Color(0xFF825A3D),
                                                  fontFamily: 'Times New Roman',
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.attach_money,
                                              color: Color(0xFFB77B57),
                                              size: 14,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              "Fare: LKR ${data['fare_amount'] ?? 'N/A'}",
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF825A3D),
                                                fontFamily: 'Times New Roman',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    trailing: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFB77B57),
                                        borderRadius: BorderRadius.circular(18),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(
                                              0xFF825A3D,
                                            ).withOpacity(0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        onPressed: () {
                                          _acceptRide(
                                            rideRequests[index].id,
                                            data,
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          "Accept",
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            fontFamily: 'Times New Roman',
                                          ),
                                        ),
                                      ),
                                    ),
                                    onTap: () {
                                      _showRideDetails(rideRequests[index]);
                                    },
                                  ),
                                );
                              } catch (e) {
                                print(
                                  "Error building ListTile for rideRequests[$index]: $e",
                                );
                                return ListTile(
                                  title: Text(
                                    "Error: Failed to load ride data - $e",
                                  ),
                                );
                              }
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (acceptedRideId != null && acceptedRideData != null)
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _showAcceptedRideDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB8D8BA),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 3,
                    shadowColor: Colors.brown.withOpacity(0.3),
                  ),
                  child: const Text(
                    "View Ride Details",
                    style: TextStyle(
                      color: Color(0xFF4E342E),
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                if (rideStatus == RideStatus.arrived)
                  ElevatedButton(
                    onPressed: _startRide,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 3,
                      shadowColor: Colors.green.withOpacity(0.3),
                    ),
                    child: const Text(
                      "Start Ride",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                if (rideStatus == RideStatus.started)
                  ElevatedButton(
                    onPressed: _updateRouteToDropoff,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 3,
                      shadowColor: Colors.blue.withOpacity(0.3),
                    ),
                    child: const Text(
                      "Update Route",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                if ([
                  RideStatus.accepted,
                  RideStatus.arrived,
                  RideStatus.started,
                ].contains(rideStatus))
                  ElevatedButton(
                    onPressed: _cancelRide,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE57373),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 3,
                      shadowColor: Colors.deepOrange.withOpacity(0.3),
                    ),
                    child: const Text(
                      "Cancel Ride",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                // DEBUG: Manual arrival test button
                if (rideStatus == RideStatus.accepted &&
                    acceptedRideData != null)
                  ElevatedButton(
                    onPressed: () async {
                      var pickup = acceptedRideData!['pickup_location'];
                      if (pickup != null) {
                        LatLng pickupLatLng = LatLng(
                          pickup['latitude'] as double,
                          pickup['longitude'] as double,
                        );
                        print("🧪 MANUAL ARRIVAL TEST TRIGGERED");
                        await _markArrivedAtPickup(pickupLatLng);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      "TEST ARRIVAL",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                // DEBUG: Manual dropoff test button
                if (rideStatus == RideStatus.started &&
                    acceptedRideData != null)
                  ElevatedButton(
                    onPressed: () async {
                      var dropoff = acceptedRideData!['dropoff_location'];
                      if (dropoff != null) {
                        LatLng dropoffLatLng = LatLng(
                          dropoff['latitude'] as double,
                          dropoff['longitude'] as double,
                        );
                        print("🧪 MANUAL DROPOFF TEST TRIGGERED");
                        _showTripCompletionDialog();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purple,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      "TEST DROPOFF",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),

        // Floating Chat Button - positioned nicely with bohemian+pet theme
        if (acceptedRideId != null && acceptedRideData != null)
          Positioned(
            top:
                MediaQuery.of(context).size.height *
                0.15, // 15% from top for better visibility
            right: 16,
            child: FloatingChatButton(
              tripId: acceptedRideId!,
              chatData: {
                'customerName': acceptedRideData?['userName'] ?? 'Customer',
                'customerId': acceptedRideData?['userID'] ?? '',
                'driverName':
                    'Driver', // We'll get this from Firebase if needed
              },
              isDriver: true,
            ),
          ),
      ],
    );
  }

  // Show trip completion dialog when driver arrives at dropoff
  void _showTripCompletionDialog() {
    // Get the fare amount from accepted ride data
    String fareAmount = acceptedRideData?['fare_amount']?.toString() ?? 'N/A';

    showDialog(
      context: context,
      barrierDismissible: false, // User must complete or cancel
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.flag, color: Colors.green, size: 30),
              SizedBox(width: 10),
              Text(
                "Trip Completed!",
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Trip completion message
              Text(
                "🎉 Trip Successfully Completed!",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 15),

              // Fare amount display - highlighted
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  border: Border.all(color: Colors.green.shade300, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.monetization_on, color: Colors.green, size: 40),
                    SizedBox(height: 8),
                    Text(
                      "Trip Fare",
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                    Text(
                      "LKR $fareAmount",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 15),
              Text(
                "Thank you for completing this trip safely!",
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Just close dialog, don't complete trip
              },
              child: Text("Not Yet", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _completeTrip();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                "Confirm & Complete Trip",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Complete the trip
  Future<void> _completeTrip() async {
    if (acceptedRideId == null || rideStatus != RideStatus.started) {
      print("Cannot complete trip: No active ride or ride not started");
      Fluttertoast.showToast(msg: "No active trip to complete");
      return;
    }

    try {
      // Update ride status to completed
      await FirebaseFirestore.instance
          .collection('all_ride_requests')
          .doc(acceptedRideId)
          .update({
            'status': 'completed',
            'completed_at': FieldValue.serverTimestamp(),
          });

      // Save earnings data for the driver
      await _saveEarningsData();

      // Remove driver's accepted ride
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .update({'acceptedRide': FieldValue.delete()});

      // Get fare amount for success message
      String fareAmount = acceptedRideData?['fare_amount']?.toString() ?? 'N/A';

      // Reset driver state
      setState(() {
        _markers.clear();
        _polyLineSet.clear();
        _lastRouteCoordinates = null;
        acceptedRideId = null;
        acceptedRideData = null;
        rideStatus = RideStatus.none;
        hasArrivedAtPickup = false;
      });

      // Stop monitoring the completed ride
      _stopMonitoringAcceptedRide();

      // Show detailed success message with fare
      _showTripCompletedSuccessDialog(fareAmount);

      print("✅ Trip completed successfully - Fare: LKR $fareAmount");

      // Update camera back to driver location
      if (driverCurrentPosition != null && newGoogleMapController != null) {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLng(
            LatLng(
              driverCurrentPosition!.latitude,
              driverCurrentPosition!.longitude,
            ),
          ),
        );
      }
    } catch (e) {
      print("❌ Error completing trip: $e");
      Fluttertoast.showToast(
        msg: "Error completing trip: $e",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  // Save earnings data to Firestore for the driver
  Future<void> _saveEarningsData() async {
    if (currentUser == null ||
        acceptedRideData == null ||
        acceptedRideId == null) {
      print("❌ Cannot save earnings: Missing user, ride data, or ride ID");
      return;
    }

    try {
      // Prepare earnings data
      Map<String, dynamic> earningsData = {
        'ride_id': acceptedRideId,
        'fare_amount': acceptedRideData!['fare_amount'] ?? 0,
        'pickup_location_name':
            acceptedRideData!['pickup_location']?['name'] ?? 'Unknown',
        'pickup_latitude': acceptedRideData!['pickup_location']?['latitude'],
        'pickup_longitude': acceptedRideData!['pickup_location']?['longitude'],
        'dropoff_location_name':
            acceptedRideData!['dropoff_location']?['name'] ?? 'Unknown',
        'dropoff_latitude': acceptedRideData!['dropoff_location']?['latitude'],
        'dropoff_longitude':
            acceptedRideData!['dropoff_location']?['longitude'],
        'user_name': acceptedRideData!['user_name'] ?? 'Unknown',
        'user_id': acceptedRideData!['user_id'],
        'vehicle_type': acceptedRideData!['vehicle_type'] ?? 'Unknown',
        'completed_at': FieldValue.serverTimestamp(),
        'driver_id': currentUser!.uid,
      };

      // Save to driver earnings collection
      await FirebaseFirestore.instance
          .collection('driver_earnings')
          .doc(currentUser!.uid)
          .collection('completed_trips')
          .doc(acceptedRideId)
          .set(earningsData);

      print("✅ Earnings data saved successfully for trip: $acceptedRideId");
      print("💰 Fare amount: LKR ${acceptedRideData!['fare_amount']}");
    } catch (e) {
      print("❌ Error saving earnings data: $e");
      // Don't show error to user as the trip is already completed
      // Just log the error for debugging
    }
  }

  // Show trip completed success dialog with fare details
  void _showTripCompletedSuccessDialog(String fareAmount) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Column(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 60),
              SizedBox(height: 10),
              Text(
                "Trip Completed!",
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "🎉 Congratulations!",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 15),

              // Fare display box
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade50, Colors.green.shade100],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: Colors.green.shade300, width: 2),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.green.withOpacity(0.1),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      "Trip Earning",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.currency_exchange,
                          color: Colors.green.shade700,
                          size: 28,
                        ),
                        SizedBox(width: 8),
                        Text(
                          "LKR $fareAmount",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20),
              Text(
                "Thank you for providing excellent service!\nYou're ready for your next trip.",
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            Container(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  // Show a toast message as well
                  Fluttertoast.showToast(
                    msg: "Trip completed! Fare: LKR $fareAmount 🎉",
                    backgroundColor: Colors.green,
                    textColor: Colors.white,
                    toastLength: Toast.LENGTH_LONG,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: Text(
                  "Continue",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Extension to capitalize strings
extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
