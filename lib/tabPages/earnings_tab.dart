import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EarningsTabPage extends StatefulWidget {
  const EarningsTabPage({super.key});

  @override
  State<EarningsTabPage> createState() => _EarningsTabPageState();
}

class _EarningsTabPageState extends State<EarningsTabPage> {
  User? currentUser;
  List<Map<String, dynamic>> completedTrips = [];
  double totalEarnings = 0.0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    currentUser = FirebaseAuth.instance.currentUser;
    _loadEarningsData();
  }

  Future<void> _loadEarningsData() async {
    if (currentUser == null) return;

    try {
      setState(() {
        isLoading = true;
      });

      // Get all completed trips for this driver
      QuerySnapshot earningsSnapshot = await FirebaseFirestore.instance
          .collection('driver_earnings')
          .doc(currentUser!.uid)
          .collection('completed_trips')
          .orderBy('completed_at', descending: true)
          .get();

      List<Map<String, dynamic>> trips = [];
      double total = 0.0;

      for (DocumentSnapshot doc in earningsSnapshot.docs) {
        Map<String, dynamic> tripData = doc.data() as Map<String, dynamic>;
        trips.add(tripData);

        // Calculate total earnings
        double fareAmount =
            double.tryParse(tripData['fare_amount']?.toString() ?? '0') ?? 0.0;
        total += fareAmount;
      }

      setState(() {
        completedTrips = trips;
        totalEarnings = total;
        isLoading = false;
      });
    } catch (e) {
      print("Error loading earnings data: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  String _formatDateTime(Timestamp? timestamp) {
    if (timestamp == null) return 'Unknown';
    DateTime dateTime = timestamp.toDate();
    return '${_getMonthName(dateTime.month)} ${dateTime.day}, ${dateTime.year} - ${_formatTime(dateTime)}';
  }

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'Unknown';
    DateTime dateTime = timestamp.toDate();
    return '${_getMonthName(dateTime.month)} ${dateTime.day}, ${dateTime.year}';
  }

  String _getMonthName(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month];
  }

  String _formatTime(DateTime dateTime) {
    int hour = dateTime.hour;
    int minute = dateTime.minute;
    String period = hour >= 12 ? 'PM' : 'AM';

    if (hour > 12) hour -= 12;
    if (hour == 0) hour = 12;

    String minuteStr = minute.toString().padLeft(2, '0');
    return '$hour:$minuteStr $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFF5E1),
      appBar: AppBar(
        title: Text(
          'My Earnings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontFamily: 'Times New Roman',
          ),
        ),
        backgroundColor: Color(0xFFB77B57),
        elevation: 5,
        shadowColor: Color(0xFF825A3D).withOpacity(0.3),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: _loadEarningsData,
            icon: Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
      body: isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFFB77B57)),
                  SizedBox(height: 16),
                  Text(
                    'Loading earnings...',
                    style: TextStyle(
                      color: Color(0xFF825A3D),
                      fontFamily: 'Times New Roman',
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Total Earnings Summary Card
                Container(
                  width: double.infinity,
                  margin: EdgeInsets.all(16),
                  padding: EdgeInsets.all(20),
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
                      Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet,
                            color: Colors.white,
                            size: 32,
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Total Earnings',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Times New Roman',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LKR ${totalEarnings.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Times New Roman',
                                ),
                              ),
                              Text(
                                '${completedTrips.length} trips completed',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 14,
                                  fontFamily: 'Times New Roman',
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            Icons.trending_up,
                            color: Colors.white,
                            size: 40,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Trip History Header
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.history, color: Color(0xFFB77B57)),
                      SizedBox(width: 8),
                      Text(
                        'Trip History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF825A3D),
                          fontFamily: 'Times New Roman',
                        ),
                      ),
                    ],
                  ),
                ),

                // Trip List
                Expanded(
                  child: completedTrips.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.no_accounts,
                                size: 80,
                                color: Color(0xFF825A3D).withOpacity(0.4),
                              ),
                              SizedBox(height: 16),
                              Text(
                                'No trips completed yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Color(0xFF825A3D),
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'Times New Roman',
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Start accepting rides to see your earnings here!',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF825A3D).withOpacity(0.7),
                                  fontFamily: 'Times New Roman',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadEarningsData,
                          child: ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            itemCount: completedTrips.length,
                            itemBuilder: (context, index) {
                              Map<String, dynamic> trip = completedTrips[index];
                              double fareAmount =
                                  double.tryParse(
                                    trip['fare_amount']?.toString() ?? '0',
                                  ) ??
                                  0.0;

                              return Container(
                                margin: EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(
                                        0xFF825A3D,
                                      ).withOpacity(0.15),
                                      blurRadius: 10,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                  border: Border.all(
                                    color: Color(0xFFB77B57).withOpacity(0.2),
                                    width: 1,
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Trip header with date and fare
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _formatDate(trip['completed_at']),
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Color(
                                                0xFF825A3D,
                                              ).withOpacity(0.7),
                                              fontWeight: FontWeight.w500,
                                              fontFamily: 'Times New Roman',
                                            ),
                                          ),
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Color(0xFFFFF5E1),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: Color(
                                                  0xFFB77B57,
                                                ).withOpacity(0.3),
                                              ),
                                            ),
                                            child: Text(
                                              'LKR ${fareAmount.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                color: Color(0xFF825A3D),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                fontFamily: 'Times New Roman',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      SizedBox(height: 12),

                                      // Trip details
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.radio_button_checked,
                                            color: Color(0xFFB77B57),
                                            size: 16,
                                          ),
                                          SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              trip['pickup_location_name'] ??
                                                  'Unknown pickup',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: Color(0xFF825A3D),
                                                fontFamily: 'Times New Roman',
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),

                                      Padding(
                                        padding: EdgeInsets.only(left: 12),
                                        child: Container(
                                          height: 20,
                                          width: 2,
                                          color: Color(
                                            0xFFB77B57,
                                          ).withOpacity(0.4),
                                        ),
                                      ),

                                      Row(
                                        children: [
                                          Icon(
                                            Icons.location_on,
                                            color: Color(0xFFC97C5D),
                                            size: 16,
                                          ),
                                          SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              trip['dropoff_location_name'] ??
                                                  'Unknown dropoff',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: Color(0xFF825A3D),
                                                fontFamily: 'Times New Roman',
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),

                                      SizedBox(height: 12),

                                      // Additional trip info
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.person,
                                            color: Color(0xFFB77B57),
                                            size: 16,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            trip['user_name'] ??
                                                'Unknown passenger',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Color(
                                                0xFF825A3D,
                                              ).withOpacity(0.8),
                                              fontFamily: 'Times New Roman',
                                            ),
                                          ),
                                          Spacer(),
                                          Icon(
                                            Icons.access_time,
                                            color: Color(
                                              0xFF825A3D,
                                            ).withOpacity(0.6),
                                            size: 16,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            _formatDateTime(
                                              trip['completed_at'],
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Color(
                                                0xFF825A3D,
                                              ).withOpacity(0.6),
                                              fontFamily: 'Times New Roman',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
