import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class DriverRatingsTab extends StatefulWidget {
  const DriverRatingsTab({super.key});

  @override
  State<DriverRatingsTab> createState() => _DriverRatingsTabState();
}

class _DriverRatingsTabState extends State<DriverRatingsTab> {
  User? currentUser;
  Map<String, dynamic>? driverStats;
  List<Map<String, dynamic>> recentRatings = [];
  bool isLoading = true;
  StreamSubscription<DocumentSnapshot>? driverStatsSubscription;
  StreamSubscription<QuerySnapshot>? ratingsSubscription;

  @override
  void initState() {
    super.initState();
    currentUser = FirebaseAuth.instance.currentUser;
    _setupRealTimeListeners();
  }

  @override
  void dispose() {
    driverStatsSubscription?.cancel();
    ratingsSubscription?.cancel();
    super.dispose();
  }

  void _setupRealTimeListeners() {
    if (currentUser == null) return;

    // Listen to driver stats updates (rating and count)
    driverStatsSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser!.uid)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists && mounted) {
            setState(() {
              driverStats = snapshot.data() as Map<String, dynamic>;
              isLoading = false;
            });
            print(
              "DRIVER RATINGS: Stats updated for driver ${currentUser!.uid} - Rating: ${driverStats?['rating']}, Count: ${driverStats?['rating_count']}",
            );
          }
        });

    // Listen to recent ratings for this driver
    print(
      "DRIVER RATINGS: Setting up listener for driver: ${currentUser!.uid}",
    );
    ratingsSubscription = FirebaseFirestore.instance
        .collection('ride_ratings')
        .where('driver_id', isEqualTo: currentUser!.uid)
        .orderBy('created_at', descending: true)
        .limit(20)
        .snapshots()
        .listen((snapshot) {
          if (mounted) {
            setState(() {
              recentRatings = snapshot.docs
                  .map((doc) => {...doc.data(), 'id': doc.id})
                  .toList();
            });
            print(
              "DRIVER RATINGS: Loaded ${recentRatings.length} recent ratings for driver ${currentUser!.uid}",
            );
            for (var rating in recentRatings.take(3)) {
              String customerName = rating['customer_name'] ?? 'Anonymous';
              print(
                "DRIVER RATINGS: Recent rating - ${rating['rating']} stars from $customerName (ride ${rating['ride_id']})",
              );
            }
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(child: CircularProgressIndicator(color: Color(0xFFB77B57)));
    }

    double rating = (driverStats?['rating'] ?? 0.0).toDouble();
    int ratingCount = (driverStats?['rating_count'] ?? 0).toInt();

    return Scaffold(
      backgroundColor: Color(0xFFFFF5E1),
      body: RefreshIndicator(
        onRefresh: () async {
          _setupRealTimeListeners();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Overall Rating Card
              _buildOverallRatingCard(rating, ratingCount),
              const SizedBox(height: 20),

              // Rating Breakdown
              _buildRatingBreakdown(),
              const SizedBox(height: 20),

              // Recent Ratings List
              _buildRecentRatingsList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverallRatingCard(double rating, int ratingCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFB77B57), Color(0xFFC97C5D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF825A3D).withOpacity(0.3),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.star, color: Colors.amber, size: 50),
          const SizedBox(height: 10),
          Text(
            rating.toStringAsFixed(1),
            style: TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
              fontFamily: 'Times New Roman',
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return Icon(
                Icons.star,
                color: index < rating ? Colors.amber : Colors.white54,
                size: 24,
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            "$ratingCount ${ratingCount == 1 ? 'Review' : 'Reviews'}",
            style: TextStyle(
              color: Colors.white70,
              fontSize: 16,
              fontFamily: 'Times New Roman',
            ),
          ),
          if (ratingCount == 0)
            Text(
              "Complete trips to receive ratings",
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontStyle: FontStyle.italic,
                fontFamily: 'Times New Roman',
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRatingBreakdown() {
    Map<int, int> ratingCounts = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};

    for (var rating in recentRatings) {
      int stars = (rating['rating'] ?? 0).toInt();
      if (stars >= 1 && stars <= 5) {
        ratingCounts[stars] = (ratingCounts[stars] ?? 0) + 1;
      }
    }

    int totalRatings = ratingCounts.values.fold(0, (a, b) => a + b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF825A3D).withOpacity(0.15),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
        border: Border.all(color: Color(0xFFB77B57).withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Rating Breakdown",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF825A3D),
              fontFamily: 'Times New Roman',
            ),
          ),
          const SizedBox(height: 15),
          if (totalRatings == 0)
            Text(
              "No ratings yet",
              style: TextStyle(
                color: Color(0xFF825A3D).withOpacity(0.6),
                fontStyle: FontStyle.italic,
                fontFamily: 'Times New Roman',
              ),
            )
          else
            ...List.generate(5, (index) {
              int stars = 5 - index;
              int count = ratingCounts[stars] ?? 0;
              double percentage = totalRatings > 0 ? count / totalRatings : 0;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(
                      "$stars",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Times New Roman',
                        color: Color(0xFF825A3D),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.star, color: Colors.amber, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: percentage,
                        backgroundColor: Color(0xFFFFF5E1),
                        valueColor: AlwaysStoppedAnimation(Color(0xFFB77B57)),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      "$count",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF825A3D).withOpacity(0.7),
                        fontFamily: 'Times New Roman',
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRecentRatingsList() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF825A3D).withOpacity(0.15),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
        border: Border.all(color: Color(0xFFB77B57).withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Recent Reviews",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF825A3D),
              fontFamily: 'Times New Roman',
            ),
          ),
          const SizedBox(height: 15),
          if (recentRatings.isEmpty)
            Text(
              "No reviews yet",
              style: TextStyle(
                color: Color(0xFF825A3D).withOpacity(0.6),
                fontStyle: FontStyle.italic,
                fontFamily: 'Times New Roman',
              ),
            )
          else
            ...recentRatings.map((rating) => _buildRatingItem(rating)),
        ],
      ),
    );
  }

  Widget _buildRatingItem(Map<String, dynamic> rating) {
    int stars = (rating['rating'] ?? 0).toInt();
    String feedback = rating['feedback'] ?? '';
    String customerName = rating['customer_name'] ?? 'Anonymous Customer';
    Timestamp? createdAt = rating['created_at'];
    String pickup = rating['pickup_location']?['name'] ?? 'Unknown pickup';
    String dropoff =
        rating['dropoff_location']?['name'] ?? 'Unknown destination';

    String timeAgo = '';
    if (createdAt != null) {
      DateTime ratingTime = createdAt.toDate();
      Duration difference = DateTime.now().difference(ratingTime);

      if (difference.inDays > 0) {
        timeAgo =
            '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
      } else if (difference.inHours > 0) {
        timeAgo =
            '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
      } else if (difference.inMinutes > 0) {
        timeAgo =
            '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
      } else {
        timeAgo = 'Just now';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Color(0xFFFFF5E1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Color(0xFFB77B57).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF825A3D).withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    Icons.star,
                    color: index < stars ? Colors.amber : Colors.grey[300],
                    size: 20,
                  );
                }),
              ),
              if (timeAgo.isNotEmpty)
                Text(
                  timeAgo,
                  style: TextStyle(
                    color: Color(0xFF825A3D).withOpacity(0.7),
                    fontSize: 12,
                    fontFamily: 'Times New Roman',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Customer name row
          Row(
            children: [
              Icon(Icons.person, size: 16, color: Color(0xFFB77B57)),
              const SizedBox(width: 6),
              Text(
                "Customer: $customerName",
                style: TextStyle(
                  color: Color(0xFF825A3D),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Times New Roman',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          Text(
            "Trip: ${pickup.length > 30 ? pickup.substring(0, 30) + '...' : pickup} → ${dropoff.length > 30 ? dropoff.substring(0, 30) + '...' : dropoff}",
            style: TextStyle(
              color: Color(0xFF825A3D).withOpacity(0.8),
              fontSize: 13,
              fontFamily: 'Times New Roman',
            ),
          ),
          if (feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              feedback,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF825A3D),
                fontFamily: 'Times New Roman',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
