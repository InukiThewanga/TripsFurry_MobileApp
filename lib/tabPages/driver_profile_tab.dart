import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:furry_trips_test/screens/login_screen.dart';
import 'package:furry_trips_test/screens/edit_profile_screen.dart';
import 'package:furry_trips_test/screens/settings_screen.dart';

class DriverProfileTab extends StatefulWidget {
  const DriverProfileTab({super.key});

  @override
  State<DriverProfileTab> createState() => _DriverProfileTabState();
}

class _DriverProfileTabState extends State<DriverProfileTab> {
  User? currentUser;
  Map<String, dynamic>? driverData;
  bool isLoading = true;
  StreamSubscription<DocumentSnapshot>? driverDataSubscription;

  @override
  void initState() {
    super.initState();
    currentUser = FirebaseAuth.instance.currentUser;
    _loadDriverProfile();
    _setupRealTimeListener();
  }

  @override
  void dispose() {
    driverDataSubscription?.cancel();
    super.dispose();
  }

  void _setupRealTimeListener() {
    if (currentUser == null) return;

    // Listen to real-time updates for rating changes
    print(
      "DRIVER PROFILE: Setting up real-time listener for driver: ${currentUser!.uid}",
    );
    driverDataSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser!.uid)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists && mounted) {
            setState(() {
              driverData = snapshot.data() as Map<String, dynamic>;
            });
            print(
              "DRIVER PROFILE: Rating updated for driver ${currentUser!.uid} - ${driverData?['rating']} (${driverData?['rating_count']} reviews)",
            );
          }
        });
  }

  Future<void> _loadDriverProfile() async {
    if (currentUser == null) return;

    try {
      setState(() {
        isLoading = true;
      });

      // Try to load from drivers collection first, then fallback to users
      DocumentSnapshot driverDoc = await FirebaseFirestore.instance
          .collection('drivers')
          .doc(currentUser!.uid)
          .get();

      if (driverDoc.exists) {
        setState(() {
          driverData = driverDoc.data() as Map<String, dynamic>;
          isLoading = false;
        });
        print("Profile loaded from drivers collection");
        print(
          "Vehicle data: vehicleType=${driverData?['vehicleType']}, vehicleModel=${driverData?['vehicleModel']}",
        );
      } else {
        // Fallback to users collection
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser!.uid)
            .get();

        if (userDoc.exists) {
          setState(() {
            driverData = userDoc.data() as Map<String, dynamic>;
            isLoading = false;
          });
          print("Profile loaded from users collection");
          print(
            "Vehicle data: vehicleType=${driverData?['vehicleType']}, vehicleModel=${driverData?['vehicleModel']}",
          );
        } else {
          print("No profile data found in either collection");
        }
      }
    } catch (e) {
      print("Error loading driver profile: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _signOut() async {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: Color(0xFFFFF5E1),
          title: Row(
            children: [
              Icon(Icons.logout, color: Color(0xFFB77B57)),
              SizedBox(width: 10),
              Text(
                "Sign Out",
                style: TextStyle(
                  color: Color(0xFF825A3D),
                  fontFamily: 'Times New Roman',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            "Are you sure you want to sign out?\n\n🐾 Thanks for using Furry Trips!",
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF825A3D),
              fontFamily: 'Times New Roman',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                "Cancel",
                style: TextStyle(
                  color: Color(0xFF825A3D).withOpacity(0.7),
                  fontFamily: 'Times New Roman',
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await FirebaseAuth.instance.signOut();
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (context) => LoginScreen()),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFFB77B57),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                elevation: 3,
                shadowColor: Color(0xFF825A3D).withOpacity(0.3),
              ),
              child: Text(
                "Sign Out",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Times New Roman',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFF5E1),
      body: isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFFB77B57)),
                  SizedBox(height: 16),
                  Text(
                    "Loading your profile... 🐕",
                    style: TextStyle(
                      color: Color(0xFF825A3D),
                      fontFamily: 'Times New Roman',
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Header with gradient background
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFFB77B57),
                          Color(0xFFC97C5D),
                          Color(0xFF825A3D),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFF825A3D).withOpacity(0.3),
                          blurRadius: 15,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          children: [
                            // Pet-themed header
                            Row(
                              children: [
                                Text("🏠", style: TextStyle(fontSize: 32)),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Furry Trips Driver",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Times New Roman',
                                        ),
                                      ),
                                      Text(
                                        "🐾 Your pets' travel companion",
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.9),
                                          fontSize: 14,
                                          fontFamily: 'Times New Roman',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text("🐕", style: TextStyle(fontSize: 32)),
                              ],
                            ),

                            SizedBox(height: 30),

                            // Profile Avatar
                            Container(
                              padding: EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 60,
                                backgroundColor: Color(0xFFFFF5E1),
                                backgroundImage:
                                    driverData?['profileImageUrl'] != null
                                    ? NetworkImage(
                                        driverData!['profileImageUrl'],
                                      )
                                    : null,
                                child: driverData?['profileImageUrl'] == null
                                    ? Text(
                                        _getInitials(),
                                        style: TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF825A3D),
                                          fontFamily: 'Times New Roman',
                                        ),
                                      )
                                    : null,
                              ),
                            ),

                            SizedBox(height: 16),

                            // Driver Name
                            Text(
                              driverData?['name'] ?? 'Driver',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Times New Roman',
                              ),
                            ),

                            Text(
                              "🚗 Professional Pet Transport Driver",
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 16,
                                fontFamily: 'Times New Roman',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 20),

                  // Profile Information Cards
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        // Personal Information Card
                        _buildInfoCard(
                          title: "🏠 Personal Information",
                          children: [
                            _buildInfoRow(
                              "📧 Email",
                              driverData?['email'] ?? 'Not provided',
                            ),
                            _buildInfoRow(
                              "📱 Phone",
                              driverData?['phone'] ?? 'Not provided',
                            ),
                            _buildInfoRow(
                              "🆔 Driver ID",
                              currentUser?.uid.substring(0, 8) ?? 'Unknown',
                            ),
                            _buildInfoRow(
                              "📅 Member Since",
                              _formatDate(driverData?['created_at']),
                            ),
                          ],
                        ),

                        SizedBox(height: 16),

                        // Bio Section (if available)
                        if (driverData?['bio'] != null &&
                            driverData!['bio'].toString().trim().isNotEmpty)
                          _buildInfoCard(
                            title: "📝 About Me",
                            children: [
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Color(0xFFFFF5E1),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Color(0xFFB77B57).withOpacity(0.3),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0xFF825A3D).withOpacity(0.1),
                                      blurRadius: 8,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  driverData!['bio'],
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF825A3D),
                                    height: 1.4,
                                    fontFamily: 'Times New Roman',
                                  ),
                                ),
                              ),
                            ],
                          ),

                        if (driverData?['bio'] != null &&
                            driverData!['bio'].toString().trim().isNotEmpty)
                          SizedBox(height: 16),

                        // Vehicle Information Card
                        _buildInfoCard(
                          title: "🚗 Vehicle Information",
                          children: [
                            _buildInfoRow(
                              "🚙 Vehicle Type",
                              _formatVehicleType(driverData?['vehicleType']) ??
                                  'Not specified',
                            ),
                            _buildInfoRow(
                              "🏷️ Vehicle Model",
                              driverData?['vehicleModel'] ?? 'Not specified',
                            ),
                            _buildInfoRow(
                              "🎨 Color",
                              driverData?['vehicleColor'] ?? 'Not specified',
                            ),
                            _buildInfoRow(
                              "🔢 License Plate",
                              driverData?['vehicleNumber'] ?? 'Not specified',
                            ),
                            _buildInfoRow(
                              "🐾 Pet-Friendly",
                              "Yes! Specialized for pets",
                            ),
                            _buildInfoRow(
                              "✅ Status",
                              driverData?['status'] ?? 'Active',
                            ),
                          ],
                        ),

                        SizedBox(height: 20),

                        // Action Buttons
                        _buildActionButton(
                          icon: Icons.edit,
                          title: "Edit Profile",
                          subtitle: "Update your information & profile picture",
                          color: Colors.blue,
                          onTap: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EditProfileScreen(),
                              ),
                            );

                            // Reload profile if changes were made
                            if (result == true) {
                              _loadDriverProfile();
                            }
                          },
                        ),

                        SizedBox(height: 12),

                        _buildActionButton(
                          icon: Icons.settings,
                          title: "Settings",
                          subtitle: "App preferences, password & notifications",
                          color: Colors.teal,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const SettingsScreen(),
                              ),
                            );
                          },
                        ),

                        SizedBox(height: 12),

                        _buildActionButton(
                          icon: Icons.help,
                          title: "Help & Support",
                          subtitle: "Get help with your account",
                          color: Colors.purple,
                          onTap: () {
                            // TODO: Navigate to help screen
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  "Help center coming soon! 🐕",
                                  style: TextStyle(
                                    fontFamily: 'Times New Roman',
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: Color(0xFFB77B57),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                            );
                          },
                        ),

                        SizedBox(height: 20),

                        // Sign Out Button
                        Container(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _signOut,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFFB77B57),
                              padding: EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              elevation: 5,
                              shadowColor: Color(0xFF825A3D).withOpacity(0.3),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.logout, color: Colors.white),
                                SizedBox(width: 8),
                                Text(
                                  "Sign Out",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Times New Roman',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(height: 20),

                        // Footer with app version
                        Text(
                          "🐾 Furry Trips v1.0.0\nMade with ❤️ for pet lovers",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF825A3D).withOpacity(0.7),
                            fontSize: 12,
                            fontFamily: 'Times New Roman',
                          ),
                        ),

                        SizedBox(height: 30),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  String _getInitials() {
    if (driverData?['name'] != null) {
      List<String> names = driverData!['name'].toString().split(' ');
      if (names.length >= 2) {
        return '${names[0][0]}${names[1][0]}'.toUpperCase();
      } else if (names.isNotEmpty) {
        return names[0][0].toUpperCase();
      }
    }
    return '🚗';
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Recently joined';
    try {
      if (timestamp is Timestamp) {
        DateTime date = timestamp.toDate();
        return '${_getMonthName(date.month)} ${date.year}';
      }
    } catch (e) {
      return 'Recently joined';
    }
    return 'Recently joined';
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

  String? _formatVehicleType(String? vehicleType) {
    if (vehicleType == null) return null;

    switch (vehicleType.toLowerCase()) {
      case 'car':
        return '🚗 Car';
      case 'bike':
        return '🏍️ Motorcycle';
      case 'tuk':
        return '🛺 Tuk Tuk';
      default:
        return '🚙 ${vehicleType[0].toUpperCase()}${vehicleType.substring(1).toLowerCase()}';
    }
  }

  Widget _buildInfoCard({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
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
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF825A3D),
                fontFamily: 'Times New Roman',
              ),
            ),
            SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF825A3D).withOpacity(0.7),
                fontWeight: FontWeight.w500,
                fontFamily: 'Times New Roman',
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF825A3D),
                fontWeight: FontWeight.w600,
                fontFamily: 'Times New Roman',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Color(0xFFB77B57).withOpacity(0.2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0xFF825A3D).withOpacity(0.1),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Color(0xFFB77B57).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Color(0xFFB77B57), size: 24),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF825A3D),
                        fontFamily: 'Times New Roman',
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF825A3D).withOpacity(0.7),
                        fontFamily: 'Times New Roman',
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: Color(0xFFB77B57).withOpacity(0.6),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
