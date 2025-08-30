import 'dart:async';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_geofire/flutter_geofire.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:furry_trips_test/assistants/assistant_methods.dart';
import 'package:furry_trips_test/assistants/geofire_assistants.dart';
import 'package:furry_trips_test/info_handler/app_info.dart';
import 'package:furry_trips_test/models/active_nearby_available_drivers.dart';
import 'package:furry_trips_test/models/direction_details_info.dart';
import 'package:furry_trips_test/models/directions.dart';
import 'package:furry_trips_test/models/user_models.dart';
import 'package:furry_trips_test/screens/drawer_screen.dart';
import 'package:furry_trips_test/screens/precise_pickup_location.dart';
import 'package:furry_trips_test/screens/search_places_screen.dart';
import 'package:furry_trips_test/widgets/customer_chat_widget.dart';
import 'package:furry_trips_test/widgets/floating_chat_button.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  final Completer<GoogleMapController> _controllerGoogleMap = Completer();
  GoogleMapController? newGoogleMapController;
  UserModels? userModelsCurrentInfo;
  bool isUserInfoLoaded = false;
  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(6.927079, 79.861244),
    zoom: 14.4746,
  );
  GlobalKey<ScaffoldState> sKey = GlobalKey<ScaffoldState>();
  double searchLocationContainerHeight = 220;
  double bottomPaddingOfMap = 230;
  double suggestedRidesContainerHeight = 0;
  Position? userCurrentPosition;
  LocationPermission? _locationPermission;
  String? userDropOffAddress;
  List<LatLng> pLineCoordinatesList = [];
  Set<Polyline> polyLineSet = {};
  Set<Marker> markersSet = {};
  Set<Circle> circlesSet = {};
  bool activeNearbyDriverKeysLoaded = false;
  bool isDriverAvailable = false;
  BitmapDescriptor? activeNearbyIcon;
  String selectedVehicleType = "";
  String? rideRequestId;
  String rideStatus = "none";
  StreamSubscription<Position>? streamSubscriptionPosition;
  StreamSubscription<DocumentSnapshot>? rideStatusSubscription;
  StreamSubscription<dynamic>? driverLocationSubscription;
  DirectionDetailsInfo? tripDirectionDetailsInfo;
  Map<String, dynamic>? driverDetails;
  bool isDriverDetailsDialogOpen = false;
  BitmapDescriptor? driverMarkerIcon;
  bool hasShownRatingDialogThisSession = false;

  @override
  void initState() {
    super.initState();
    print("CUSTOMER: MainPage initState called");
    _loadUserInfo();
    checkIfLocationPermissionAllowed();
    loadCustomMarker();
    loadDriverMarkerIcon();
    checkExistingRideRequest();
  }

  Future<void> _loadUserInfo() async {
    print("CUSTOMER: _loadUserInfo called");
    try {
      await AssistantMethods.readCurrentOnlineUserInfo();
      if (mounted) {
        setState(() {
          isUserInfoLoaded = true;
        });
      }
      print("User info loaded: ${userModelsCurrentInfo?.name}");
    } catch (e) {
      print("Error loading user info: $e");
      if (mounted) {
        Fluttertoast.showToast(msg: "Oops! Failed to load your info 😿");
      }
    }
  }

  Future<void> checkExistingRideRequest() async {
    String? userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      print("CUSTOMER: No user logged in");
      if (mounted) {
        Fluttertoast.showToast(msg: "Please log in first! 🐾");
      }
      await locateUserPosition();
      return;
    }

    try {
      print("CUSTOMER: Checking for existing ride for user: $userId");

      // First check for active rides
      var activeQuerySnapshot = await FirebaseFirestore.instance
          .collection("all_ride_requests")
          .where("user_id", isEqualTo: userId)
          .where(
            "status",
            whereIn: ["requested", "accepted", "arrived", "onride", "started"],
          )
          .limit(1)
          .get();

      if (activeQuerySnapshot.docs.isNotEmpty) {
        // Handle active ride
        var rideData = activeQuerySnapshot.docs.first.data();
        String status = rideData["status"] ?? "none";
        String docId = activeQuerySnapshot.docs.first.id;
        String? rideIdField = rideData["ride_request_id"];
        print(
          "CUSTOMER: Found existing ride with status: $status, docId: $docId, rideIdField: $rideIdField",
        );

        if (mounted) {
          setState(() {
            rideRequestId = docId;
            rideStatus = rideData["status"];
            selectedVehicleType = rideData["vehicle_type"] ?? "";
          });
          print(
            "CUSTOMER: Set rideRequestId to: $rideRequestId, rideStatus to: $rideStatus",
          );
        }

        // Handle pickup and dropoff locations
        if (rideData["pickup_location"] != null) {
          var pickup = rideData["pickup_location"];
          userCurrentPosition = Position(
            latitude: pickup["latitude"],
            longitude: pickup["longitude"],
            timestamp: DateTime.now(),
            accuracy: 1.0,
            altitude: 0.0,
            heading: 0.0,
            speed: 0.0,
            speedAccuracy: 0.0,
            altitudeAccuracy: 0.0,
            headingAccuracy: 0.0,
          );
          if (mounted) {
            Provider.of<AppInfo>(
              context,
              listen: false,
            ).updatePickUpLocationAddress(
              Directions(
                locationLatitude: pickup["latitude"],
                locationLongitude: pickup["longitude"],
                locationName: pickup["name"],
              ),
            );
          }

          try {
            final controller = await _controllerGoogleMap.future.timeout(
              const Duration(seconds: 5),
              onTimeout: () =>
                  throw TimeoutException("Map controller not initialized"),
            );
            if (mounted) {
              await controller.animateCamera(
                CameraUpdate.newCameraPosition(
                  CameraPosition(
                    target: LatLng(pickup["latitude"], pickup["longitude"]),
                    zoom: 14,
                  ),
                ),
              );
            }
          } catch (e) {
            print("Error animating camera to pickup location: $e");
            if (mounted) {
              Fluttertoast.showToast(msg: "Failed to adjust map view: $e");
            }
          }

          if (rideData["dropoff_location"] != null) {
            var dropoff = rideData["dropoff_location"];
            if (mounted) {
              Provider.of<AppInfo>(
                context,
                listen: false,
              ).updateDropOffLocationAddress(
                Directions(
                  locationLatitude: dropoff["latitude"],
                  locationLongitude: dropoff["longitude"],
                  locationName: dropoff["name"],
                ),
              );
            }
            if (rideData["status"] != "accepted" &&
                rideData["status"] != "started") {
              await drawPolyLineFromOriginToDestination();
            }
          }
        }

        if ((rideData["status"] == "accepted" ||
                rideData["status"] == "started") &&
            rideData["driver_id"] != null) {
          print(
            "CUSTOMER: Fetching driver details for driverId: ${rideData["driver_id"]}",
          );
          await _fetchDriverDetails(rideData["driver_id"]);
          await drawPolyLineToDriver(rideData["driver_id"]);
        }

        print("CUSTOMER: Setting up ride status listener...");
        listenForRideStatus();
      } else {
        // No active ride found, check for recently completed rides that need rating
        await _checkForCompletedRideToRate(userId);
        await locateUserPosition();
      }
    } catch (e) {
      print("CUSTOMER: Error checking existing ride: $e");
      if (mounted) {
        Fluttertoast.showToast(msg: "Error checking ride status: $e");
      }
      await locateUserPosition();
    }
  }

  Future<void> _checkForCompletedRideToRate(String userId) async {
    try {
      print("CUSTOMER: Checking for completed rides to rate");

      // Check SharedPreferences to see if we've already shown rating for recent rides
      SharedPreferences prefs = await SharedPreferences.getInstance();

      // Get all completed rides for this user (without orderBy to avoid index issues)
      var completedRides = await FirebaseFirestore.instance
          .collection("all_ride_requests")
          .where("user_id", isEqualTo: userId)
          .where("status", isEqualTo: "completed")
          .get();

      print("CUSTOMER: Found ${completedRides.docs.length} completed rides");

      // Get current time to check recency (only very recent rides - 2 hours)
      DateTime twoHoursAgo = DateTime.now().subtract(const Duration(hours: 2));

      // Sort by completion time in memory and check for recent unrated rides
      List<QueryDocumentSnapshot> sortedRides = completedRides.docs.toList();
      sortedRides.sort((a, b) {
        var aTimestamp =
            (a.data() as Map<String, dynamic>)["completed_at"] as Timestamp?;
        var bTimestamp =
            (b.data() as Map<String, dynamic>)["completed_at"] as Timestamp?;

        if (aTimestamp == null && bTimestamp == null) return 0;
        if (aTimestamp == null) return 1;
        if (bTimestamp == null) return -1;

        return bTimestamp.compareTo(aTimestamp); // Most recent first
      });

      for (var rideDoc in sortedRides.take(5)) {
        // Only check the 5 most recent
        var rideData = rideDoc.data() as Map<String, dynamic>;
        String rideId = rideDoc.id;

        // Check if this ride was completed recently
        Timestamp? completedAtTimestamp = rideData["completed_at"];
        if (completedAtTimestamp != null) {
          DateTime completedAt = completedAtTimestamp.toDate();

          // Check if completed within last 2 hours and not yet rated
          if (completedAt.isAfter(twoHoursAgo)) {
            String ratingKey = "rated_ride_$rideId";
            bool alreadyRated = prefs.getBool(ratingKey) ?? false;

            if (!alreadyRated && !hasShownRatingDialogThisSession) {
              print(
                "CUSTOMER: Found unrated recent ride: $rideId, completed at: $completedAt",
              );

              // Show rating dialog for this ride
              hasShownRatingDialogThisSession = true;
              await _showRatingDialog(rideId, rideData);
              return; // Only show one rating dialog at a time
            } else {
              print("CUSTOMER: Ride $rideId already rated");
            }
          } else {
            print(
              "CUSTOMER: Ride $rideId completed too long ago: $completedAt",
            );
          }
        } else {
          print("CUSTOMER: Ride $rideId has no completion timestamp");
        }
      }

      print("CUSTOMER: No recent unrated rides found");
    } catch (e) {
      print("CUSTOMER: Error checking for completed rides: $e");

      // If we can't check for completed rides, that's okay - just continue with normal flow
      // The rating dialog will still be shown when a ride is completed in real-time
    }
  }

  Future<void> _showRatingDialog(
    String rideId,
    Map<String, dynamic> rideData,
  ) async {
    if (!mounted) return;

    int selectedRating = 0;
    String feedback = "";
    TextEditingController feedbackController = TextEditingController();

    return showDialog(
      context: context,
      barrierDismissible: true, // Allow dismissal by tapping outside
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return WillPopScope(
              onWillPop: () async {
                // Allow dismissal but mark as skipped when back button or outside tap
                print("CUSTOMER: User dismissed rating dialog");
                SharedPreferences prefs = await SharedPreferences.getInstance();
                await prefs.setBool("rated_ride_$rideId", true);
                return true; // Allow dismissal
              },
              child: AlertDialog(
                backgroundColor: const Color(0xFFF1F8E9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Stack(
                  children: [
                    Positioned(
                      right: 0,
                      top: -10,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF2E7D32)),
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (rideRequestId != null) {
                            _markRideAsRated(rideRequestId!);
                          }
                        },
                      ),
                    ),
                    Column(
                      children: [
                        const Icon(
                          Icons.star_rate,
                          color: Color(0xFF2E7D32),
                          size: 40,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          "🐾 Rate Your Pet Journey",
                          style: TextStyle(
                            color: Color(0xFF2E7D32),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                content: Container(
                  width: double.maxFinite,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "How was your furry friend's travel experience? 🐕🐈",
                        style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),

                      // Star Rating
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (index) {
                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                selectedRating = index + 1;
                              });
                            },
                            child: Icon(
                              Icons.star,
                              size: 40,
                              color: index < selectedRating
                                  ? Colors.amber
                                  : Colors.grey[300],
                            ),
                          );
                        }),
                      ),

                      const SizedBox(height: 20),

                      // Feedback TextField
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: TextField(
                          controller: feedbackController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: "Share your feedback (optional)",
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.all(15),
                          ),
                          onChanged: (value) {
                            feedback = value;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  Row(
                    children: [
                      // Skip/Close button
                      Expanded(
                        flex: 1,
                        child: TextButton(
                          onPressed: () {
                            print("CUSTOMER: User skipped rating");
                            // Mark as "skipped" so we don't show this again
                            SharedPreferences.getInstance().then((prefs) {
                              prefs.setBool("rated_ride_$rideId", true);
                            });
                            Navigator.of(context).pop();
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: Colors.grey[400]!),
                            ),
                          ),
                          child: Text(
                            "Skip",
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Submit rating button
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            if (selectedRating > 0) {
                              await _submitRating(
                                rideId,
                                rideData,
                                selectedRating,
                                feedback,
                              );
                              Navigator.of(context).pop();
                            } else {
                              Fluttertoast.showToast(
                                msg:
                                    "Please select a rating for your furry ride! 🌟",
                                backgroundColor: Colors.red,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2E7D32),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            "Submit Rating",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _submitRating(
    String rideId,
    Map<String, dynamic> rideData,
    int rating,
    String feedback,
  ) async {
    try {
      String? userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      String? driverId = rideData["driver_id"];
      if (driverId == null) {
        print("CUSTOMER: ERROR - No driver_id found in ride data");
        return;
      }

      print(
        "CUSTOMER: Submitting rating for driver: $driverId, rating: $rating stars",
      );

      // Get customer name from current user or ride data
      String customerName = "Anonymous";
      if (rideData["user_name"] != null) {
        customerName = rideData["user_name"];
      } else {
        // Fallback: try to get from Firebase Auth
        User? currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser?.displayName != null &&
            currentUser!.displayName!.isNotEmpty) {
          customerName = currentUser.displayName!;
        } else {
          // Last resort: try to fetch from users collection
          try {
            DocumentSnapshot userDoc = await FirebaseFirestore.instance
                .collection('users')
                .doc(userId)
                .get();
            if (userDoc.exists) {
              Map<String, dynamic> userData =
                  userDoc.data() as Map<String, dynamic>;
              customerName = userData['name'] ?? "Anonymous";
            }
          } catch (e) {
            print("Could not fetch customer name: $e");
          }
        }
      }

      print("CUSTOMER: Customer name for rating: $customerName");

      // Save rating to Firestore
      await FirebaseFirestore.instance.collection("ride_ratings").add({
        "ride_id": rideId,
        "user_id": userId,
        "customer_name": customerName,
        "driver_id": driverId,
        "rating": rating,
        "feedback": feedback,
        "created_at": FieldValue.serverTimestamp(),
        "pickup_location": rideData["pickup_location"],
        "dropoff_location": rideData["dropoff_location"],
        "fare_amount": rideData["fare_amount"],
      });

      print(
        "CUSTOMER: Rating saved to ride_ratings collection for driver: $driverId",
      );

      // Update driver's average rating
      await _updateDriverRating(driverId, rating);

      // Mark this ride as rated in SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool("rated_ride_$rideId", true);

      // Reset session flag so customer can rate future trips
      hasShownRatingDialogThisSession = false;

      print("CUSTOMER: Rating submitted successfully - $rating stars");

      if (mounted) {
        Fluttertoast.showToast(
          msg: "🐾 Thank you for your pet travel feedback!",
          backgroundColor: const Color(0xFF2E7D32),
        );
      }
    } catch (e) {
      print("CUSTOMER: Error submitting rating: $e");
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Failed to submit rating: $e",
          backgroundColor: Colors.red,
        );
      }
    }
  }

  Future<void> _updateDriverRating(String driverId, int newRating) async {
    try {
      print(
        "CUSTOMER: Updating rating for driver: $driverId with $newRating stars",
      );

      DocumentReference driverRef = FirebaseFirestore.instance
          .collection("users")
          .doc(driverId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot driverSnapshot = await transaction.get(driverRef);

        if (driverSnapshot.exists) {
          Map<String, dynamic> driverData =
              driverSnapshot.data() as Map<String, dynamic>;

          double currentRating = (driverData["rating"] ?? 0.0).toDouble();
          int ratingCount = (driverData["rating_count"] ?? 0).toInt();

          // Calculate new average rating
          double totalRating = (currentRating * ratingCount) + newRating;
          int newRatingCount = ratingCount + 1;
          double newAverageRating = totalRating / newRatingCount;

          transaction.update(driverRef, {
            "rating": newAverageRating,
            "rating_count": newRatingCount,
          });

          print(
            "DRIVER: Updated rating to $newAverageRating ($newRatingCount reviews)",
          );
        }
      });
    } catch (e) {
      print("Error updating driver rating: $e");
    }
  }

  Future<void> _markRideAsRated(String rideId) async {
    try {
      print("CUSTOMER: Marking ride as rated (skipped) - $rideId");

      // Mark this ride as rated in SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool("rated_ride_$rideId", true);

      // Reset session flag so customer can rate future trips
      hasShownRatingDialogThisSession = false;

      print("CUSTOMER: Ride marked as rated/skipped successfully");
    } catch (e) {
      print("CUSTOMER: Error marking ride as rated: $e");
    }
  }

  Future<void> _saveCompletedTrip(
    String rideId,
    Map<String, dynamic> rideData,
  ) async {
    try {
      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        print("CUSTOMER: Cannot save trip - no authenticated user");
        return;
      }

      print(
        "CUSTOMER: Saving completed trip to customer_trips collection: $rideId",
      );

      // Prepare trip data for customer_trips collection
      Map<String, dynamic> tripData = {
        'ride_id': rideId,
        'pickup_location': rideData['pickup_location'],
        'dropoff_location': rideData['dropoff_location'],
        'driver_id': rideData['driver_id'],
        'driver_name':
            rideData['driver_name'] ??
            driverDetails?['name'] ??
            'Unknown Driver',
        'vehicle_type': rideData['vehicle_type'] ?? 'car',
        'fare_amount': rideData['fare_amount'],
        'status': 'completed',
        'completed_at': FieldValue.serverTimestamp(),
        'user_id': currentUser.uid,
        'user_name': currentUser.displayName ?? 'Unknown User',
      };

      // Save to customer_trips collection
      await FirebaseFirestore.instance
          .collection('customer_trips')
          .doc(currentUser.uid)
          .collection('trips')
          .doc(rideId)
          .set(tripData);

      print(
        "CUSTOMER: Trip saved successfully to customer_trips - Fare: ${rideData['fare_amount']}",
      );
    } catch (e) {
      print("CUSTOMER: Error saving completed trip: $e");
    }
  }

  Future<void> _fetchDriverDetails(String driverId) async {
    try {
      DocumentSnapshot driverDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(driverId)
          .get();

      if (driverDoc.exists) {
        if (mounted) {
          setState(() {
            driverDetails = driverDoc.data() as Map<String, dynamic>;
          });
        }
        print("Driver details fetched: ${driverDetails?['name']}");
        if (mounted && !isDriverDetailsDialogOpen) {
          _showDriverDetailsDialog();
        }
      } else {
        print("Driver document not found for ID: $driverId");
        if (mounted) {
          Fluttertoast.showToast(msg: "Driver details not found");
        }
      }
    } catch (e) {
      print("Error fetching driver details: $e");
      if (mounted) {
        Fluttertoast.showToast(msg: "Failed to fetch driver details: $e");
      }
    }
  }

  void _showDriverDetailsDialog() {
    if (driverDetails == null || isDriverDetailsDialogOpen || !mounted) return;

    setState(() {
      isDriverDetailsDialogOpen = true;
    });

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.7,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F8E9),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFF2E7D32),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.directions_car, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          "Your Driver: ${driverDetails!['name'] ?? 'Unknown'}",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          if (mounted) {
                            Navigator.of(context).pop();
                            setState(() {
                              isDriverDetailsDialogOpen = false;
                            });
                          }
                        },
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: const Color(0xFF2E7D32),
                        child: Text(
                          driverDetails!['name']
                                  ?.substring(0, 1)
                                  .toUpperCase() ??
                              'D',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driverDetails!['name'] ?? 'Unknown Driver',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF2E7D32),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Vehicle: ${driverDetails!['vehicleType'] ?? 'Unknown'}",
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Phone: ${driverDetails!['phone'] ?? 'N/A'}",
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (rideRequestId != null &&
                    (rideStatus == "accepted" ||
                        rideStatus == "arrived" ||
                        rideStatus == "onride" ||
                        rideStatus == "started"))
                  Expanded(
                    child: CustomerChatWidget(
                      tripId: rideRequestId!,
                      driverDetails: driverDetails!,
                    ),
                  )
                else
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(32),
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 64,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Chat will be available once\nyour driver accepts the ride',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ).then((_) {
      if (mounted) {
        setState(() {
          isDriverDetailsDialogOpen = false;
        });
      }
    });
  }

  void _showTripCompletedDialog(Map<String, dynamic>? rideData) {
    String fareAmount = rideData?['fare_amount']?.toString() ?? 'N/A';
    String pickupLocation = rideData?['pickup_location']?['name'] ?? 'Unknown';
    String dropoffLocation =
        rideData?['dropoff_location']?['name'] ?? 'Unknown';
    String driverName = driverDetails?['name'] ?? 'Your driver';

    if (mounted) {
      Fluttertoast.showToast(
        msg: "🎉 Safe arrival! Your furry friend's journey is complete! 🐾",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.TOP,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );
    }

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return WillPopScope(
            onWillPop: () async => false,
            child: AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Column(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 60),
                  SizedBox(height: 10),
                  Text(
                    "🐾 Pet Journey Complete!",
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
                    "🎉 You've arrived safely!",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 15),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Trip Summary",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(height: 12),
                        _buildTripDetailRow("From:", pickupLocation),
                        SizedBox(height: 8),
                        _buildTripDetailRow("To:", dropoffLocation),
                        SizedBox(height: 8),
                        _buildTripDetailRow("Driver:", driverName),
                        SizedBox(height: 12),
                        Divider(color: Colors.grey.shade400),
                        SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Total Fare:",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            Row(
                              children: [
                                Icon(
                                  Icons.currency_exchange,
                                  color: Colors.green,
                                  size: 20,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  "LKR $fareAmount",
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 20),
                  Text(
                    "Thank you for choosing our service!\nWe hope you had a pleasant journey.",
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
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      "OK",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
  }

  Widget _buildTripDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> loadCustomMarker() async {
    try {
      final ByteData byteData = await rootBundle.load('images/car.png');
      final Uint8List imageData = byteData.buffer.asUint8List();
      final ui.Codec codec = await ui.instantiateImageCodec(
        imageData,
        targetWidth: 100,
      );
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ByteData? resizedByteData = await frameInfo.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (resizedByteData != null && mounted) {
        setState(() {
          activeNearbyIcon = BitmapDescriptor.fromBytes(
            resizedByteData.buffer.asUint8List(),
          );
        });
      }
    } catch (e) {
      print("Error loading marker: $e");
      if (mounted) {
        setState(() {
          activeNearbyIcon = BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueBlue,
          );
        });
      }
    }
  }

  Future<void> loadDriverMarkerIcon() async {
    try {
      final ByteData byteData = await rootBundle.load('images/driver_car.png');
      final Uint8List imageData = byteData.buffer.asUint8List();
      final ui.Codec codec = await ui.instantiateImageCodec(
        imageData,
        targetWidth: 80,
      );
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ByteData? resizedByteData = await frameInfo.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (resizedByteData != null && mounted) {
        setState(() {
          driverMarkerIcon = BitmapDescriptor.fromBytes(
            resizedByteData.buffer.asUint8List(),
          );
        });
      }
    } catch (e) {
      print("Error loading driver marker: $e");
      if (mounted) {
        setState(() {
          driverMarkerIcon = BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          );
        });
      }
    }
  }

  Future<void> checkIfLocationPermissionAllowed() async {
    _locationPermission = await Geolocator.requestPermission();
    if (_locationPermission == LocationPermission.denied) {
      _locationPermission = await Geolocator.requestPermission();
    }
    if (_locationPermission == LocationPermission.deniedForever) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Location permissions are permanently denied.",
        );
      }
    }
  }

  Future<void> locateUserPosition() async {
    if (rideRequestId != null) return;

    try {
      Position cPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      userCurrentPosition = cPosition;
      LatLng latLngPosition = LatLng(cPosition.latitude, cPosition.longitude);
      CameraPosition cameraPosition = CameraPosition(
        target: latLngPosition,
        zoom: 14,
      );
      if (newGoogleMapController != null && mounted) {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newCameraPosition(cameraPosition),
        );
      }
      String humanReadableAddress =
          await AssistantMethods.searchAddessForGeographicCoOrdinates(
            userCurrentPosition!,
            context,
          );
      print("This is your address: $humanReadableAddress");
      await initializeGeoFireListener();
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Error locating position: $e");
      }
    }
  }

  Future<void> initializeGeoFireListener() async {
    try {
      await Geofire.initialize("activeDrivers");
      Geofire.queryAtLocation(
        userCurrentPosition!.latitude,
        userCurrentPosition!.longitude,
        10,
      )!.listen((map) async {
        if (map != null && mounted) {
          var callBack = map["callBack"];
          String? driverId = map["key"]?.toString();
          double? latitude = map["latitude"];
          double? longitude = map["longitude"];

          if (driverId == null || driverId.isEmpty) {
            print(
              "Warning: Received null or empty driverId in GeoFire listener",
            );
            return;
          }

          DocumentSnapshot snapshot = await FirebaseFirestore.instance
              .collection("users")
              .doc(driverId)
              .get();
          if (snapshot.exists) {
            Map<String, dynamic>? driverData =
                snapshot.data() as Map<String, dynamic>?;
            if (driverData != null && driverData["isAvailable"] == true) {
              switch (callBack) {
                case Geofire.onKeyEntered:
                case Geofire.onKeyMoved:
                  ActiveNearbyAvailableDrivers driver =
                      ActiveNearbyAvailableDrivers()
                        ..driverId = driverId
                        ..locationLatitude = latitude
                        ..locationLongitude = longitude;
                  GeofireAssistants.activeNearByAvailableDriversList.add(
                    driver,
                  );
                  await displayActiveDriversOnMap();
                  break;
                case Geofire.onKeyExited:
                  GeofireAssistants.deleteOfflineDriverFromList(driverId);
                  await displayActiveDriversOnMap();
                  break;
                case Geofire.onGeoQueryReady:
                  activeNearbyDriverKeysLoaded = true;
                  await displayActiveDriversOnMap();
                  break;
              }
            }
          }
          if (mounted) {
            setState(() {});
          }
        }
      });
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Error initializing GeoFire: $e");
      }
      print("GeoFire listener error: $e");
    }
  }

  Future<void> displayActiveDriversOnMap() async {
    if (!mounted) return;
    setState(() {
      markersSet.removeWhere((m) => m.markerId.value.startsWith("driver_"));
      circlesSet.clear();
      for (var driver in GeofireAssistants.activeNearByAvailableDriversList) {
        LatLng position = LatLng(
          driver.locationLatitude!,
          driver.locationLongitude!,
        );
        Marker marker = Marker(
          markerId: MarkerId("driver_${driver.driverId}"),
          position: position,
          icon:
              activeNearbyIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          infoWindow: InfoWindow(title: "Driver ${driver.driverId}"),
        );
        markersSet.add(marker);
      }
    });
  }

  Future<void> drawPolyLineFromOriginToDestination() async {
    var origin = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userPickUpLocation;
    var destination = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userDropOffLocation;
    if (origin == null || destination == null) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Pickup or drop-off location missing");
      }
      return;
    }
    var originLatLng = LatLng(
      origin.locationLatitude!,
      origin.locationLongitude!,
    );
    var destLatLng = LatLng(
      destination.locationLatitude!,
      destination.locationLongitude!,
    );
    var directionDetailsInfo =
        await AssistantMethods.obtainOriginalToDestinationDirectionDetails(
          originLatLng,
          destLatLng,
        );
    if (directionDetailsInfo == null) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Failed to fetch route details");
      }
      return;
    }
    if (mounted) {
      setState(() {
        tripDirectionDetailsInfo = directionDetailsInfo;
      });
    }
    PolylinePoints pPoints = PolylinePoints();
    List<PointLatLng> decodedPoints = pPoints.decodePolyline(
      directionDetailsInfo.e_points!,
    );
    pLineCoordinatesList.clear();
    decodedPoints.forEach((point) {
      pLineCoordinatesList.add(LatLng(point.latitude, point.longitude));
    });
    if (mounted) {
      setState(() {
        polyLineSet.clear();
        polyLineSet.add(
          Polyline(
            polylineId: const PolylineId("polylineID"),
            color: Colors.blue,
            points: pLineCoordinatesList,
            jointType: JointType.round,
            width: 5,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            geodesic: true,
          ),
        );
      });
    }
    LatLngBounds boundsLatLng;
    if (originLatLng.latitude > destLatLng.latitude &&
        originLatLng.longitude > destLatLng.longitude) {
      boundsLatLng = LatLngBounds(
        southwest: destLatLng,
        northeast: originLatLng,
      );
    } else if (originLatLng.longitude > destLatLng.longitude) {
      boundsLatLng = LatLngBounds(
        southwest: LatLng(originLatLng.latitude, destLatLng.longitude),
        northeast: LatLng(destLatLng.latitude, originLatLng.longitude),
      );
    } else if (originLatLng.latitude > destLatLng.latitude) {
      boundsLatLng = LatLngBounds(
        southwest: LatLng(destLatLng.latitude, originLatLng.longitude),
        northeast: LatLng(originLatLng.latitude, destLatLng.longitude),
      );
    } else {
      boundsLatLng = LatLngBounds(
        southwest: originLatLng,
        northeast: destLatLng,
      );
    }
    if (newGoogleMapController != null && mounted) {
      try {
        await newGoogleMapController!.animateCamera(
          CameraUpdate.newLatLngBounds(boundsLatLng, 65),
        );
      } catch (e) {
        print("Error animating camera: $e");
        if (mounted) {
          Fluttertoast.showToast(msg: "Failed to adjust map view: $e");
        }
      }
    }
    if (mounted) {
      setState(() {
        markersSet
          ..removeWhere(
            (m) =>
                m.markerId.value == "originID" ||
                m.markerId.value == "destinationID",
          )
          ..add(
            Marker(
              markerId: const MarkerId("originID"),
              position: originLatLng,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen,
              ),
              infoWindow: InfoWindow(
                title: origin.locationName,
                snippet: "Origin",
              ),
            ),
          )
          ..add(
            Marker(
              markerId: const MarkerId("destinationID"),
              position: destLatLng,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueRed,
              ),
              infoWindow: InfoWindow(
                title: destination.locationName,
                snippet: "Destination",
              ),
            ),
          );
        circlesSet
          ..add(
            Circle(
              circleId: const CircleId("originID"),
              center: originLatLng,
              radius: 12,
              fillColor: Colors.green,
              strokeWidth: 3,
              strokeColor: Colors.white,
            ),
          )
          ..add(
            Circle(
              circleId: const CircleId("destinationID"),
              center: destLatLng,
              radius: 12,
              fillColor: Colors.red,
              strokeWidth: 3,
              strokeColor: Colors.white,
            ),
          );
      });
    }
  }

  Future<void> drawPolyLineToDriver(String driverId) async {
    var origin = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userPickUpLocation;
    if (origin == null) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Pickup location unavailable");
      }
      return;
    }
    var originLatLng = LatLng(
      origin.locationLatitude!,
      origin.locationLongitude!,
    );

    if (mounted) {
      setState(() {
        markersSet.removeWhere((m) => m.markerId.value == "originID");
        markersSet.add(
          Marker(
            markerId: const MarkerId("originID"),
            position: originLatLng,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueGreen,
            ),
            infoWindow: InfoWindow(
              title: origin.locationName,
              snippet: "Origin",
            ),
          ),
        );
        markersSet.removeWhere((m) => m.markerId.value == "destinationID");
        circlesSet.removeWhere((c) => c.circleId.value == "destinationID");
        polyLineSet.removeWhere((p) => p.polylineId.value == "polylineID");
      });
    }

    driverLocationSubscription?.cancel();
    driverLocationSubscription = null;

    try {
      await Geofire.initialize("activeDrivers");
      driverLocationSubscription =
          Geofire.queryAtLocation(
            originLatLng.latitude,
            originLatLng.longitude,
            50,
          )?.listen((map) async {
            if (map != null &&
                mounted &&
                (rideStatus == "accepted" || rideStatus == "started")) {
              if (map["key"] == driverId) {
                double? latitude = map["latitude"];
                double? longitude = map["longitude"];
                if (latitude != null && longitude != null) {
                  LatLng driverLatLng = LatLng(latitude, longitude);
                  PolylinePoints polylinePoints = PolylinePoints();

                  LatLng routeStart, routeEnd;
                  String routeColor;

                  if (rideStatus == "started") {
                    var destination = Provider.of<AppInfo>(
                      context,
                      listen: false,
                    ).userDropOffLocation;
                    if (destination != null) {
                      routeStart = originLatLng;
                      routeEnd = LatLng(
                        destination.locationLatitude!,
                        destination.locationLongitude!,
                      );
                      routeColor = "green";
                      print(
                        "CUSTOMER: Updating route - Pickup to destination (ride started)",
                      );
                    } else {
                      print(
                        "CUSTOMER: Warning - No destination available for started ride",
                      );
                      return;
                    }
                  } else {
                    routeStart = originLatLng;
                    routeEnd = driverLatLng;
                    routeColor = "blue";
                    print(
                      "CUSTOMER: Updating route - Pickup to driver (ride accepted)",
                    );
                  }

                  try {
                    PolylineResult result = await polylinePoints
                        .getRouteBetweenCoordinates(
                          'AIzaSyDEYvd3hABmVTa6wUY-oL3S9t2C2Hu35lE',
                          PointLatLng(
                            routeStart.latitude,
                            routeStart.longitude,
                          ),
                          PointLatLng(routeEnd.latitude, routeEnd.longitude),
                          travelMode: TravelMode.driving,
                        );

                    if (result.points.isNotEmpty) {
                      List<LatLng> polylineCoordinates = [];
                      for (var point in result.points) {
                        polylineCoordinates.add(
                          LatLng(point.latitude, point.longitude),
                        );
                      }

                      if (mounted) {
                        setState(() {
                          polyLineSet.removeWhere(
                            (p) => p.polylineId.value == "driverRoute",
                          );
                          polyLineSet.add(
                            Polyline(
                              polylineId: const PolylineId("driverRoute"),
                              color: routeColor == "green"
                                  ? Colors.green
                                  : Colors.blue,
                              points: polylineCoordinates,
                              jointType: JointType.round,
                              width: 5,
                              startCap: Cap.roundCap,
                              endCap: Cap.roundCap,
                              geodesic: true,
                            ),
                          );

                          markersSet.removeWhere(
                            (m) => m.markerId.value == "driverID",
                          );
                          markersSet.add(
                            Marker(
                              markerId: const MarkerId("driverID"),
                              position: driverLatLng,
                              icon:
                                  driverMarkerIcon ??
                                  BitmapDescriptor.defaultMarkerWithHue(
                                    BitmapDescriptor.hueOrange,
                                  ),
                              infoWindow: InfoWindow(
                                title: driverDetails?['name'] ?? "Driver",
                                snippet: rideStatus == "started"
                                    ? "Taking you to destination"
                                    : "Coming to pick you up",
                              ),
                            ),
                          );

                          if (rideStatus == "started") {
                            var destination = Provider.of<AppInfo>(
                              context,
                              listen: false,
                            ).userDropOffLocation;
                            if (destination != null) {
                              markersSet.removeWhere(
                                (m) => m.markerId.value == "destinationID",
                              );
                              markersSet.add(
                                Marker(
                                  markerId: const MarkerId("destinationID"),
                                  position: LatLng(
                                    destination.locationLatitude!,
                                    destination.locationLongitude!,
                                  ),
                                  icon: BitmapDescriptor.defaultMarkerWithHue(
                                    BitmapDescriptor.hueRed,
                                  ),
                                  infoWindow: InfoWindow(
                                    title:
                                        destination.locationName ??
                                        "Destination",
                                    snippet: "Drop-off Location",
                                  ),
                                ),
                              );
                            }
                          }
                        });
                      }

                      if (newGoogleMapController != null && mounted) {
                        try {
                          LatLngBounds bounds;
                          if (rideStatus == "started") {
                            bounds = LatLngBounds(
                              southwest: LatLng(
                                driverLatLng.latitude < routeEnd.latitude
                                    ? driverLatLng.latitude
                                    : routeEnd.latitude,
                                driverLatLng.longitude < routeEnd.longitude
                                    ? driverLatLng.longitude
                                    : routeEnd.longitude,
                              ),
                              northeast: LatLng(
                                driverLatLng.latitude > routeEnd.latitude
                                    ? driverLatLng.latitude
                                    : routeEnd.latitude,
                                driverLatLng.longitude > routeEnd.longitude
                                    ? driverLatLng.longitude
                                    : routeEnd.longitude,
                              ),
                            );
                          } else {
                            bounds = LatLngBounds(
                              southwest: LatLng(
                                originLatLng.latitude < driverLatLng.latitude
                                    ? originLatLng.latitude
                                    : driverLatLng.latitude,
                                originLatLng.longitude < driverLatLng.longitude
                                    ? originLatLng.longitude
                                    : driverLatLng.longitude,
                              ),
                              northeast: LatLng(
                                originLatLng.latitude > driverLatLng.latitude
                                    ? originLatLng.latitude
                                    : driverLatLng.latitude,
                                originLatLng.longitude > driverLatLng.longitude
                                    ? originLatLng.longitude
                                    : driverLatLng.longitude,
                              ),
                            );
                          }

                          await newGoogleMapController!.animateCamera(
                            CameraUpdate.newLatLngBounds(bounds, 50),
                          );
                        } catch (e) {
                          print("Error animating camera to driver: $e");
                          if (mounted) {
                            Fluttertoast.showToast(
                              msg: "Failed to adjust map view: $e",
                            );
                          }
                        }
                      }
                    } else {
                      print("No polyline points returned from Directions API");
                      if (mounted) {
                        Fluttertoast.showToast(msg: "No route found to driver");
                      }
                    }
                  } catch (e) {
                    print("Error drawing polyline to driver: $e");
                    if (mounted) {
                      Fluttertoast.showToast(
                        msg: "Failed to draw route to driver: $e",
                      );
                    }
                  }
                }
              }
            }
          });
    } catch (e) {
      print("Error initializing GeoFire for driver tracking: $e");
      if (mounted) {
        Fluttertoast.showToast(msg: "Failed to track driver location: $e");
      }
    }
  }

  Future<String?> getCurrentUsername() async {
    try {
      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        print("No user is currently logged in");
        return null;
      }
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();
      if (userDoc.exists) {
        Map<String, dynamic>? userData =
            userDoc.data() as Map<String, dynamic>?;
        return userData?['username'] ??
            userData?['name'] ??
            currentUser.displayName;
      } else {
        print("User document doesn't exist");
        return null;
      }
    } catch (e) {
      print("Error fetching username: $e");
      return null;
    }
  }

  Future<void> saveRideRequestedInfo(
    DirectionDetailsInfo? tripDirectionDetailsInfo,
  ) async {
    if (!isUserInfoLoaded) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: "User info is still loading. Please try again.",
        );
      }
      return;
    }
    if (tripDirectionDetailsInfo == null) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Unable to calculate route.");
      }
      return;
    }
    if (selectedVehicleType.isEmpty) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Please select a vehicle type.");
      }
      return;
    }
    var origin = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userPickUpLocation;
    var destination = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userDropOffLocation;
    if (origin == null || destination == null) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Please set pickup and drop-off locations.",
        );
      }
      return;
    }
    try {
      String? username = await getCurrentUsername();
      var rideRequestRef = FirebaseFirestore.instance
          .collection("all_ride_requests")
          .doc();
      await rideRequestRef.set({
        "ride_request_id": rideRequestRef.id,
        "user_id":
            userModelsCurrentInfo?.id ?? FirebaseAuth.instance.currentUser?.uid,
        "user_name": username,
        "user_phone": userModelsCurrentInfo?.phone,
        "pickup_location": {
          "latitude": origin.locationLatitude,
          "longitude": origin.locationLongitude,
          "name": origin.locationName ?? 'Unknown',
        },
        "dropoff_location": {
          "latitude": destination.locationLatitude,
          "longitude": destination.locationLongitude,
          "name": destination.locationName ?? 'Unknown',
        },
        "vehicle_type": selectedVehicleType.toLowerCase(),
        "fare_amount":
            (AssistantMethods.calculateFareAmountFromOriginToDestination(
                      tripDirectionDetailsInfo,
                    ) *
                    (selectedVehicleType == "Car"
                        ? 2.0
                        : selectedVehicleType == "TukTuk"
                        ? 1.5
                        : 0.8) *
                    107)
                .toStringAsFixed(1),
        "status": "requested",
        "driver_id": null,
        "declined_by": [],
        "created_at": FieldValue.serverTimestamp(),
      });
      if (mounted) {
        setState(() {
          rideRequestId = rideRequestRef.id;
          rideStatus = "requested";
          suggestedRidesContainerHeight = 0;
          bottomPaddingOfMap = 300;
        });
      }
      if (mounted) {
        Fluttertoast.showToast(
          msg: "🐾 Pet Transport Request Sent Successfully!",
        );
      }
      streamSubscriptionPosition?.cancel();
      streamSubscriptionPosition = Geolocator.getPositionStream().listen((
        Position position,
      ) {
        if (mounted) {
          if (rideStatus != "accepted" &&
              rideStatus != "arrived" &&
              rideStatus != "onride" &&
              rideStatus != "started") {
            userCurrentPosition = position;
            updateDriverCurrentLocation();
          }
        }
      });
      listenForRideStatus();
    } catch (e) {
      print("Error sending ride request: $e");
      if (mounted) {
        Fluttertoast.showToast(msg: "Error sending ride request: $e");
      }
    }
  }

  Future<void> updateDriverCurrentLocation() async {
    if (rideStatus == "accepted" ||
        rideStatus == "arrived" ||
        rideStatus == "onride" ||
        rideStatus == "started") {
      if (driverDetails != null) {
        await drawPolyLineToDriver(driverDetails!['id']);
      }
      return;
    }

    try {
      Position newPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      userCurrentPosition = newPosition;
      LatLng latLngPosition = LatLng(
        newPosition.latitude,
        newPosition.longitude,
      );
      CameraPosition cameraPosition = CameraPosition(
        target: latLngPosition,
        zoom: 14,
      );
      if (newGoogleMapController != null && mounted) {
        try {
          await newGoogleMapController!.animateCamera(
            CameraUpdate.newCameraPosition(cameraPosition),
          );
        } catch (e) {
          print("Error animating camera: $e");
          if (mounted) {
            Fluttertoast.showToast(msg: "Failed to adjust map view: $e");
          }
        }
      }
      await AssistantMethods.searchAddessForGeographicCoOrdinates(
        newPosition,
        context,
      );
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Error updating location: $e");
      }
    }
  }

  void listenForRideStatus() {
    if (rideRequestId == null) {
      print(
        "CUSTOMER: Cannot setup ride status listener - rideRequestId is null",
      );
      return;
    }

    print(
      "CUSTOMER: Setting up ride status listener for rideRequestId: $rideRequestId",
    );
    rideStatusSubscription?.cancel();
    rideStatusSubscription = FirebaseFirestore.instance
        .collection("all_ride_requests")
        .doc(rideRequestId)
        .snapshots()
        .listen(
          (snapshot) async {
            print(
              "CUSTOMER: Ride status listener triggered - snapshot exists: ${snapshot.exists}, mounted: $mounted, data: ${snapshot.data()}",
            );

            if (snapshot.exists && mounted) {
              String newStatus = snapshot.data()?["status"] ?? "none";
              String? driverId = snapshot.data()?["driver_id"];

              if (newStatus == "completed" &&
                  driverDetails == null &&
                  driverId != null) {
                print(
                  "CUSTOMER: Driver details missing for completed trip, fetching...",
                );
                await _fetchDriverDetails(driverId);
              }

              if (mounted) {
                setState(() {
                  print(
                    "CUSTOMER: Updating UI state from $rideStatus to $newStatus",
                  );
                  rideStatus = newStatus;
                  if (newStatus != "accepted" && newStatus != "started") {
                    if (isDriverDetailsDialogOpen) {
                      Navigator.of(context).pop();
                      isDriverDetailsDialogOpen = false;
                    }
                    driverLocationSubscription?.cancel();
                    driverLocationSubscription = null;
                    polyLineSet.removeWhere(
                      (p) => p.polylineId.value == "driverRoute",
                    );
                    markersSet.removeWhere(
                      (m) => m.markerId.value == "driverID",
                    );
                    if (newStatus != "requested") {
                      markersSet.removeWhere(
                        (m) =>
                            m.markerId.value == "originID" ||
                            m.markerId.value == "destinationID",
                      );
                      circlesSet.removeWhere(
                        (c) =>
                            c.circleId.value == "originID" ||
                            c.circleId.value == "destinationID",
                      );
                      polyLineSet.removeWhere(
                        (p) => p.polylineId.value == "polylineID",
                      );
                    }
                  }
                });
              }

              if ((newStatus == "accepted" || newStatus == "started") &&
                  driverId != null) {
                print(
                  "CUSTOMER: Fetching driver details and updating routes for status: $newStatus",
                );
                await _fetchDriverDetails(driverId);
                await drawPolyLineToDriver(driverId);
                if (newStatus == "started") {
                  var destination = Provider.of<AppInfo>(
                    context,
                    listen: false,
                  ).userDropOffLocation;
                  if (destination == null &&
                      snapshot.data()?["dropoff_location"] != null) {
                    var rideDestination = snapshot.data()!["dropoff_location"];
                    Provider.of<AppInfo>(
                      context,
                      listen: false,
                    ).updateDropOffLocationAddress(
                      Directions(
                        locationLatitude: rideDestination["latitude"],
                        locationLongitude: rideDestination["longitude"],
                        locationName: rideDestination["name"],
                      ),
                    );
                    print("CUSTOMER: Updated destination from ride data");
                  }
                }
              }

              if (newStatus == "completed" || newStatus == "cancelled") {
                print(
                  "CUSTOMER: Handling trip completion/cancellation - status: $newStatus",
                );
                if (newStatus == "completed") {
                  print("CUSTOMER: Trip completed! Showing rating dialog...");

                  // Save the completed trip to customer_trips collection
                  String rideId = rideRequestId ?? "";
                  Map<String, dynamic> rideData = snapshot.data() ?? {};
                  _saveCompletedTrip(rideId, rideData);

                  // Only show rating dialog if we haven't shown one this session
                  if (!hasShownRatingDialogThisSession) {
                    // Show rating dialog immediately for completed trips
                    hasShownRatingDialogThisSession = true;

                    // Small delay to ensure UI is ready
                    Future.delayed(const Duration(milliseconds: 500), () {
                      if (mounted) {
                        _showRatingDialog(rideId, rideData);
                      }
                    });
                  } else {
                    print(
                      "CUSTOMER: Rating dialog already shown this session, skipping",
                    );
                  }
                }

                Future.delayed(Duration(seconds: 7), () async {
                  if (mounted) {
                    setState(() {
                      rideRequestId = null;
                      rideStatus = "none";
                      driverDetails = null;
                      if (isDriverDetailsDialogOpen) {
                        Navigator.of(context).pop();
                        isDriverDetailsDialogOpen = false;
                      }
                      driverLocationSubscription?.cancel();
                      driverLocationSubscription = null;
                      polyLineSet.removeWhere(
                        (p) => p.polylineId.value == "driverRoute",
                      );
                      markersSet.removeWhere(
                        (m) => m.markerId.value == "driverID",
                      );
                      markersSet.removeWhere(
                        (m) =>
                            m.markerId.value == "originID" ||
                            m.markerId.value == "destinationID",
                      );
                      circlesSet.removeWhere(
                        (c) =>
                            c.circleId.value == "originID" ||
                            c.circleId.value == "destinationID",
                      );
                      polyLineSet.removeWhere(
                        (p) => p.polylineId.value == "polylineID",
                      );
                      suggestedRidesContainerHeight = 0;
                      bottomPaddingOfMap = 230;
                    });
                    rideStatusSubscription?.cancel();
                    streamSubscriptionPosition?.cancel();
                    await locateUserPosition();
                  }
                });
              }
            } else if (mounted) {
              print("CUSTOMER: Snapshot does not exist or is invalid");
              Fluttertoast.showToast(
                msg: "Ride data not found. Resetting state.",
                toastLength: Toast.LENGTH_LONG,
                backgroundColor: Colors.red,
                textColor: Colors.white,
              );
              setState(() {
                rideRequestId = null;
                rideStatus = "none";
                driverDetails = null;
                if (isDriverDetailsDialogOpen) {
                  Navigator.of(context).pop();
                  isDriverDetailsDialogOpen = false;
                }
                driverLocationSubscription?.cancel();
                driverLocationSubscription = null;
                polyLineSet.removeWhere(
                  (p) => p.polylineId.value == "driverRoute",
                );
                markersSet.removeWhere((m) => m.markerId.value == "driverID");
                markersSet.removeWhere(
                  (m) =>
                      m.markerId.value == "originID" ||
                      m.markerId.value == "destinationID",
                );
                circlesSet.removeWhere(
                  (c) =>
                      c.circleId.value == "originID" ||
                      c.circleId.value == "destinationID",
                );
                polyLineSet.removeWhere(
                  (p) => p.polylineId.value == "polylineID",
                );
                suggestedRidesContainerHeight = 0;
                bottomPaddingOfMap = 230;
              });
              rideStatusSubscription?.cancel();
              streamSubscriptionPosition?.cancel();
              await locateUserPosition();
            }
          },
          onError: (e) {
            print("CUSTOMER: Error in ride status listener: $e");
            if (mounted) {
              Fluttertoast.showToast(
                msg: "Error listening to ride status: $e",
                toastLength: Toast.LENGTH_LONG,
                backgroundColor: Colors.red,
                textColor: Colors.white,
              );
            }
          },
        );
  }

  Future<void> cancelRideRequest() async {
    try {
      if (rideRequestId != null) {
        await FirebaseFirestore.instance
            .collection("all_ride_requests")
            .doc(rideRequestId)
            .update({
              "status": "cancelled",
              "cancelled_at": FieldValue.serverTimestamp(),
            });
      }
      if (mounted) {
        setState(() {
          polyLineSet.clear();
          markersSet.clear();
          circlesSet.clear();
          suggestedRidesContainerHeight = 0;
          searchLocationContainerHeight = 220;
          bottomPaddingOfMap = 230;
          isDriverAvailable = false;
          rideRequestId = null;
          rideStatus = "none";
          driverDetails = null;
          if (isDriverDetailsDialogOpen) {
            Navigator.of(context).pop();
            isDriverDetailsDialogOpen = false;
          }
          driverLocationSubscription?.cancel();
          driverLocationSubscription = null;
        });
      }
      rideStatusSubscription?.cancel();
      streamSubscriptionPosition?.cancel();
      await locateUserPosition();
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(msg: "Error canceling ride: $e");
      }
    }
  }

  void showSuggestedRidesContainer() {
    if (mounted) {
      setState(() {
        suggestedRidesContainerHeight = 400;
        bottomPaddingOfMap = 400;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: sKey,
      drawer: const DrawerScreen(),
      body: Stack(
        children: [
          GoogleMap(
            padding: EdgeInsets.only(bottom: bottomPaddingOfMap),
            mapType: MapType.normal,
            myLocationEnabled: true,
            zoomGesturesEnabled: true,
            zoomControlsEnabled: true,
            initialCameraPosition: _kGooglePlex,
            polylines: polyLineSet,
            markers: markersSet,
            circles: circlesSet,
            onMapCreated: (GoogleMapController controller) {
              _controllerGoogleMap.complete(controller);
              newGoogleMapController = controller;
              if (mounted) {
                setState(() {
                  bottomPaddingOfMap = 230;
                });
              }
            },
          ),
          Positioned(
            top: 50,
            left: 20,
            child: GestureDetector(
              onTap: () {
                if (mounted) {
                  sKey.currentState!.openDrawer();
                }
              },
              child: const CircleAvatar(
                backgroundColor: Color(0xFFB77B57),
                radius: 24,
                child: Icon(Icons.menu, color: Color(0xFFFFC857)),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedSize(
              curve: Curves.easeIn,
              duration: const Duration(milliseconds: 120),
              child: Container(
                height: searchLocationContainerHeight,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF5E1),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromRGBO(165, 42, 42, 0.2),
                      blurRadius: 18,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              color: Color(0xFFC97C5D),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                Provider.of<AppInfo>(
                                      context,
                                    ).userPickUpLocation?.locationName ??
                                    "Not getting address",
                                style: const TextStyle(
                                  fontFamily: 'Times New Roman',
                                  color: Color(0xFF825A3D),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: () async {
                            var response = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (c) => const SearchPlacesScreen(),
                              ),
                            );
                            if (response == "obtainedDropOff" && mounted) {
                              await drawPolyLineFromOriginToDestination();
                              showSuggestedRidesContainer();
                            }
                          },
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                color: Color(0xFFC97C5D),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  Provider.of<AppInfo>(
                                        context,
                                      ).userDropOffLocation?.locationName ??
                                      "Where to?",
                                  style: const TextStyle(
                                    fontFamily: 'Times New Roman',
                                    color: Color(0xFF825A3D),
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ElevatedButton(
                              onPressed: () async {
                                if (rideRequestId != null) {
                                  Fluttertoast.showToast(
                                    msg:
                                        "Cannot change pickup location during an active ride.",
                                    backgroundColor: Color(0xFFB77B57),
                                    textColor: Colors.white,
                                  );
                                  return;
                                }
                                var response = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (c) => PrecisePickUpScreen(),
                                  ),
                                );
                                if (response != null &&
                                    response is Position &&
                                    mounted) {
                                  userCurrentPosition = response;
                                  await AssistantMethods.searchAddessForGeographicCoOrdinates(
                                    response,
                                    context,
                                  );
                                  if (newGoogleMapController != null &&
                                      mounted) {
                                    try {
                                      await newGoogleMapController!
                                          .animateCamera(
                                            CameraUpdate.newCameraPosition(
                                              CameraPosition(
                                                target: LatLng(
                                                  response.latitude,
                                                  response.longitude,
                                                ),
                                                zoom: 14,
                                              ),
                                            ),
                                          );
                                    } catch (e) {
                                      print("Error animating camera: $e");
                                      if (mounted) {
                                        Fluttertoast.showToast(
                                          msg: "Failed to adjust map view: $e",
                                        );
                                      }
                                    }
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color(0xFFB77B57),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                elevation: 4,
                                shadowColor: Colors.brown.withOpacity(0.5),
                              ),
                              child: Text(
                                "Change Pick Up location",
                                style: TextStyle(
                                  color: Color(0xFFFFF5E1),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  fontFamily: 'Georgia',
                                ),
                              ),
                            ),
                            SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () {
                                if (Provider.of<AppInfo>(
                                      context,
                                      listen: false,
                                    ).userDropOffLocation !=
                                    null) {
                                  showSuggestedRidesContainer();
                                } else if (mounted) {
                                  Fluttertoast.showToast(
                                    msg: "Please select destination location",
                                    backgroundColor: Color(0xFFB77B57),
                                    textColor: Colors.white,
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color(0xFFB77B57),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                elevation: 4,
                                shadowColor: Colors.brown.withOpacity(0.5),
                              ),
                              child: Text(
                                "Show Fare",
                                style: TextStyle(
                                  color: Color(0xFFFFF5E1),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  fontFamily: 'Georgia',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Ride Status: ${rideStatus.toUpperCase()}",
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        if (rideStatus == "requested") ...[
                          const SizedBox(height: 10),
                          const Text(
                            "Searching for nearby drivers...",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4E342E),
                            ),
                          ),
                          const SizedBox(height: 10),
                          GeofireAssistants
                                  .activeNearByAvailableDriversList
                                  .isEmpty
                              ? const Text(
                                  "No nearby drivers available",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.red,
                                  ),
                                )
                              : ListView.builder(
                                  shrinkWrap: true,
                                  physics: NeverScrollableScrollPhysics(),
                                  itemCount: GeofireAssistants
                                      .activeNearByAvailableDriversList
                                      .length,
                                  itemBuilder: (context, index) {
                                    var driver = GeofireAssistants
                                        .activeNearByAvailableDriversList[index];
                                    return FutureBuilder<DocumentSnapshot>(
                                      future: FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(driver.driverId)
                                          .get(),
                                      builder: (context, snapshot) {
                                        if (snapshot.connectionState ==
                                            ConnectionState.waiting) {
                                          return const ListTile(
                                            leading:
                                                CircularProgressIndicator(),
                                            title: Text(
                                              "Loading driver info...",
                                            ),
                                          );
                                        }
                                        if (snapshot.hasError ||
                                            !snapshot.hasData ||
                                            !snapshot.data!.exists) {
                                          return ListTile(
                                            leading: Icon(
                                              Icons.error,
                                              color: Colors.red,
                                            ),
                                            title: Text(
                                              "Driver ${driver.driverId} info unavailable",
                                            ),
                                          );
                                        }
                                        var driverData =
                                            snapshot.data!.data()
                                                as Map<String, dynamic>;
                                        return ListTile(
                                          leading: Icon(
                                            Icons.directions_car,
                                            color: Color(0xFFB77B57),
                                          ),
                                          title: Text(
                                            driverData['name'] ?? 'Unknown',
                                          ),
                                          subtitle: Text(
                                            "Vehicle: ${driverData['vehicleType'] ?? 'Unknown'}",
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                        ],
                        if (rideStatus != "none") const SizedBox(height: 10),
                        if (rideStatus != "none")
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ElevatedButton(
                                onPressed: cancelRideRequest,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: const Text(
                                  "Cancel Ride",
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                              if ((rideStatus == "accepted" ||
                                      rideStatus == "started") &&
                                  driverDetails != null) ...[
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  onPressed: _showDriverDetailsDialog,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(0xFFB77B57),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Text(
                                    "View Driver Details",
                                    style: TextStyle(
                                      color: Color(0xFFFFF5E1),
                                      fontFamily: 'Georgia',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedSize(
              curve: Curves.easeIn,
              duration: const Duration(milliseconds: 120),
              child: Container(
                height: suggestedRidesContainerHeight,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF5E1),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromRGBO(165, 42, 42, 0.2),
                      blurRadius: 18,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.pets, color: Color(0xFFB77B57)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                Provider.of<AppInfo>(
                                      context,
                                    ).userPickUpLocation?.locationName ??
                                    "Not getting address",
                                style: const TextStyle(
                                  fontFamily: 'Times New Roman',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                  color: Color(0xFF5D4037),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.place, color: Color(0xFF7D6A54)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                Provider.of<AppInfo>(
                                      context,
                                    ).userDropOffLocation?.locationName ??
                                    "Not getting address",
                                style: const TextStyle(
                                  fontFamily: 'Times New Roman',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                  color: Color(0xFF5D4037),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          "🐾 Suggested Rides",
                          style: TextStyle(
                            fontFamily: 'Times New Roman',
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF4E342E),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              GestureDetector(
                                onTap: () =>
                                    setState(() => selectedVehicleType = "Car"),
                                child: Container(
                                  width: 120,
                                  margin: EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    color: selectedVehicleType == "Car"
                                        ? const Color(0xFFD9E4C3)
                                        : const Color(0xFFEDEBD7),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selectedVehicleType == "Car"
                                          ? const Color(0xFF88A36D)
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                    boxShadow: selectedVehicleType == "Car"
                                        ? const [
                                            BoxShadow(
                                              color: Color.fromRGBO(
                                                136,
                                                163,
                                                109,
                                                0.3,
                                              ),
                                              blurRadius: 12,
                                              offset: Offset(0, 3),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    children: [
                                      Image.asset("images/car.png", scale: 6),
                                      const SizedBox(height: 10),
                                      Text(
                                        "Car",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          fontWeight: FontWeight.bold,
                                          color: selectedVehicleType == "Car"
                                              ? const Color(0xFF3E4E1B)
                                              : const Color(0xFF9E9E9E),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tripDirectionDetailsInfo != null
                                            ? "LKR ${((AssistantMethods.calculateFareAmountFromOriginToDestination(tripDirectionDetailsInfo!) * 2.0) * 107).toStringAsFixed(1)}"
                                            : "Loading...",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => setState(
                                  () => selectedVehicleType = "TukTuk",
                                ),
                                child: Container(
                                  width: 120,
                                  margin: EdgeInsets.only(right: 10),
                                  decoration: BoxDecoration(
                                    color: selectedVehicleType == "TukTuk"
                                        ? const Color(0xFFD9E4C3)
                                        : const Color(0xFFEDEBD7),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selectedVehicleType == "TukTuk"
                                          ? const Color(0xFF88A36D)
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                    boxShadow: selectedVehicleType == "TukTuk"
                                        ? const [
                                            BoxShadow(
                                              color: Color.fromRGBO(
                                                136,
                                                163,
                                                109,
                                                0.3,
                                              ),
                                              blurRadius: 12,
                                              offset: Offset(0, 3),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    children: [
                                      Image.asset(
                                        "images/tuktuk.png",
                                        scale: 6,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        "TukTuk",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          fontWeight: FontWeight.bold,
                                          color: selectedVehicleType == "TukTuk"
                                              ? const Color(0xFF3E4E1B)
                                              : const Color(0xFF9E9E9E),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tripDirectionDetailsInfo != null
                                            ? "LKR ${((AssistantMethods.calculateFareAmountFromOriginToDestination(tripDirectionDetailsInfo!) * 1.5) * 107).toStringAsFixed(1)}"
                                            : "Loading...",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => setState(
                                  () => selectedVehicleType = "Bike",
                                ),
                                child: Container(
                                  width: 120,
                                  decoration: BoxDecoration(
                                    color: selectedVehicleType == "Bike"
                                        ? const Color(0xFFD9E4C3)
                                        : const Color(0xFFEDEBD7),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selectedVehicleType == "Bike"
                                          ? const Color(0xFF88A36D)
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                    boxShadow: selectedVehicleType == "Bike"
                                        ? const [
                                            BoxShadow(
                                              color: Color.fromRGBO(
                                                136,
                                                163,
                                                109,
                                                0.3,
                                              ),
                                              blurRadius: 12,
                                              offset: Offset(0, 3),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    children: [
                                      Image.asset(
                                        "images/motorcycle.png",
                                        scale: 6,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        "Bike",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          fontWeight: FontWeight.bold,
                                          color: selectedVehicleType == "Bike"
                                              ? const Color(0xFF3E4E1B)
                                              : const Color(0xFF9E9E9E),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tripDirectionDetailsInfo != null
                                            ? "LKR ${((AssistantMethods.calculateFareAmountFromOriginToDestination(tripDirectionDetailsInfo!) * 0.8) * 107).toStringAsFixed(1)}"
                                            : "Loading...",
                                        style: TextStyle(
                                          fontFamily: 'Times New Roman',
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        GestureDetector(
                          onTap: () =>
                              saveRideRequestedInfo(tripDirectionDetailsInfo),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            decoration: const BoxDecoration(
                              color: Color(0xFFB77B57),
                              boxShadow: [
                                BoxShadow(
                                  color: Color.fromRGBO(165, 42, 42, 1.0),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                "Request a Ride",
                                style: TextStyle(
                                  fontFamily: 'Times New Roman',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (rideRequestId != null && driverDetails != null)
            Positioned(
              top: MediaQuery.of(context).size.height * 0.15,
              right: 16,
              child: FloatingChatButton(
                tripId: rideRequestId!,
                chatData: {
                  'customerName': userModelsCurrentInfo?.name ?? 'Customer',
                  'customerId': userModelsCurrentInfo?.id ?? '',
                  'driverName': driverDetails?['name'] ?? 'Driver',
                },
                isDriver: false,
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    streamSubscriptionPosition?.cancel();
    rideStatusSubscription?.cancel();
    driverLocationSubscription?.cancel();
    newGoogleMapController?.dispose();
    newGoogleMapController = null;
    super.dispose();
  }
}
