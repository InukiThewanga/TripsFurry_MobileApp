import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  User? currentUser;
  List<Map<String, dynamic>> trips = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    currentUser = FirebaseAuth.instance.currentUser;
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    if (currentUser == null) {
      print("TRIPS: User not authenticated");
      return;
    }

    try {
      print("TRIPS: Starting to load trips for user: ${currentUser!.uid}");
      setState(() {
        isLoading = true;
      });

      // Get trips from customer_trips collection first (saved trip history)
      print("TRIPS: Querying customer_trips collection...");
      QuerySnapshot customerTripsSnapshot = await FirebaseFirestore.instance
          .collection("customer_trips")
          .doc(currentUser!.uid)
          .collection("trips")
          .get();

      print(
        "TRIPS: Found ${customerTripsSnapshot.docs.length} trips in customer_trips",
      );

      List<Map<String, dynamic>> tripsList = [];

      // Add customer trips
      for (var doc in customerTripsSnapshot.docs) {
        try {
          Map<String, dynamic> tripData = doc.data() as Map<String, dynamic>;
          tripData['id'] = doc.id;
          tripData['source'] = 'customer_trips';
          tripsList.add(tripData);
          print("TRIPS: Added customer trip: ${doc.id}");
        } catch (e) {
          print("TRIPS: Error processing customer trip ${doc.id}: $e");
        }
      }

      // Also get any completed rides from all_ride_requests as fallback
      print("TRIPS: Querying all_ride_requests collection...");
      QuerySnapshot allRidesSnapshot = await FirebaseFirestore.instance
          .collection("all_ride_requests")
          .where("user_id", isEqualTo: currentUser!.uid)
          .where("status", isEqualTo: "completed")
          .get();

      print(
        "TRIPS: Found ${allRidesSnapshot.docs.length} completed rides in all_ride_requests",
      );

      // Add rides that aren't already in customer trips
      for (var doc in allRidesSnapshot.docs) {
        try {
          String rideId = doc.id;
          bool alreadyExists = tripsList.any(
            (trip) => trip['ride_id'] == rideId || trip['id'] == rideId,
          );

          if (!alreadyExists) {
            Map<String, dynamic> tripData = doc.data() as Map<String, dynamic>;

            // Enrich trip data with driver details if missing
            if (tripData['driver_id'] != null &&
                (tripData['driver_name'] == null ||
                    tripData['driver_name'] == '')) {
              try {
                print("TRIPS: Fetching driver details for trip $rideId");
                DocumentSnapshot driverDoc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(tripData['driver_id'])
                    .get();

                if (driverDoc.exists) {
                  Map<String, dynamic> driverData =
                      driverDoc.data() as Map<String, dynamic>;
                  tripData['driver_name'] =
                      driverData['name'] ?? 'Unknown Driver';
                  print("TRIPS: Driver name found: ${tripData['driver_name']}");
                } else {
                  print(
                    "TRIPS: Driver document not found for ID: ${tripData['driver_id']}",
                  );
                }
              } catch (e) {
                print(
                  "TRIPS: Error fetching driver details for trip $rideId: $e",
                );
              }
            }

            tripData['id'] = doc.id;
            tripData['ride_id'] = doc.id;
            tripData['source'] = 'all_ride_requests';
            tripsList.add(tripData);
            print(
              "TRIPS: Added ride request: ${doc.id} with driver: ${tripData['driver_name']} and fare: ${tripData['fare_amount']}",
            );
          } else {
            print("TRIPS: Skipping duplicate ride: ${rideId}");
          }
        } catch (e) {
          print("TRIPS: Error processing ride request ${doc.id}: $e");
        }
      }

      // Sort by completion date (most recent first)
      print("TRIPS: Sorting ${tripsList.length} trips by completion date...");
      tripsList.sort((a, b) {
        try {
          Timestamp? aTime = a['completed_at'];
          Timestamp? bTime = b['completed_at'];

          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;

          return bTime.compareTo(aTime);
        } catch (e) {
          print("TRIPS: Error sorting trips: $e");
          return 0;
        }
      });

      setState(() {
        trips = tripsList;
        isLoading = false;
      });

      print(
        "TRIPS: Successfully loaded ${trips.length} trips for user (${customerTripsSnapshot.docs.length} from customer_trips, ${allRidesSnapshot.docs.length} from all_ride_requests)",
      );
    } catch (e) {
      print("TRIPS: Error loading trips: $e");
      setState(() {
        isLoading = false;
        trips = []; // Set empty list on error
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F8E9),
      appBar: AppBar(
        title: const Text(
          "🐾 Your Pet Adventures",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadTrips,
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
              )
            : trips.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: trips.length,
                itemBuilder: (context, index) {
                  return _buildTripCard(trips[index]);
                },
              ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.pets, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 20),
          Text(
            "No pet adventures yet! 🐾",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Your furry friend's completed journeys will appear here",
            style: TextStyle(fontSize: 16, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    try {
      String pickupLocation =
          trip['pickup_location']?['name'] ?? 'Unknown pickup';
      String dropoffLocation =
          trip['dropoff_location']?['name'] ?? 'Unknown destination';
      String driverName = trip['driver_name'] ?? 'Unknown driver';
      String vehicleType = trip['vehicle_type'] ?? 'car';
      double fareAmount = 0.0;

      // Debug print the raw trip data
      print(
        "TRIPS: Building card for trip ${trip['id']} with data: driver_name=${trip['driver_name']}, fare_amount=${trip['fare_amount']}, driver_id=${trip['driver_id']}",
      );

      // Safely convert fare amount
      try {
        if (trip['fare_amount'] != null) {
          // Try to parse as double, whether it's stored as string or number
          if (trip['fare_amount'] is String) {
            fareAmount = double.tryParse(trip['fare_amount']) ?? 0.0;
          } else {
            fareAmount = (trip['fare_amount']).toDouble();
          }
        } else if (trip['price'] != null) {
          // Fallback to 'price' field if fare_amount is not available
          if (trip['price'] is String) {
            fareAmount = double.tryParse(trip['price']) ?? 0.0;
          } else {
            fareAmount = (trip['price']).toDouble();
          }
        } else if (trip['total_amount'] != null) {
          // Another fallback
          if (trip['total_amount'] is String) {
            fareAmount = double.tryParse(trip['total_amount']) ?? 0.0;
          } else {
            fareAmount = (trip['total_amount']).toDouble();
          }
        }
        print(
          "TRIPS: Parsed fare amount: $fareAmount (from ${trip['fare_amount']})",
        );
      } catch (e) {
        print("TRIPS: Error parsing fare amount for trip ${trip['id']}: $e");
        fareAmount = 0.0;
      }

      Timestamp? completedAt = trip['completed_at'];
      String dateTime = 'Date not available';

      // Safely format date
      try {
        if (completedAt != null) {
          DateTime date = completedAt.toDate();
          dateTime =
              '${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
        }
      } catch (e) {
        print("TRIPS: Error formatting date for trip ${trip['id']}: $e");
        dateTime = 'Date not available';
      }

      // Get vehicle icon
      IconData vehicleIcon;
      switch (vehicleType.toLowerCase()) {
        case 'motorcycle':
          vehicleIcon = Icons.motorcycle;
          break;
        case 'tuktuk':
          vehicleIcon = Icons.airport_shuttle;
          break;
        default:
          vehicleIcon = Icons.directions_car;
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Trip header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(vehicleIcon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicleType.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                      Text(
                        dateTime,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green[200]!),
                  ),
                  child: Text(
                    "COMPLETED",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.green[700],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Trip route
            Row(
              children: [
                Column(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2E7D32),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Container(width: 2, height: 30, color: Colors.grey[300]),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Colors.red[400],
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pickupLocation,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2E7D32),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        dropoffLocation,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.red[600],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Trip details
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.person, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 6),
                    Text(
                      "Driver: $driverName",
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                  ],
                ),
                Text(
                  "LKR ${fareAmount.toStringAsFixed(2)}",
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2E7D32),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } catch (e) {
      print("TRIPS: Error building trip card: $e");
      // Return a simple error card
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.red[50],
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.red[200]!),
        ),
        child: Row(
          children: [
            Icon(Icons.error, color: Colors.red[400]),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Error displaying trip data",
                style: TextStyle(
                  color: Colors.red[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }
}
