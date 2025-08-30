import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
// import 'package:furry_cab/Screens/profile_screen.dart';
// import 'package:furry_cab/global/global.dart';
// import 'package:furry_cab/splash_screen/splash_screen.dart';
import 'package:furry_trips_test/global/global.dart';
import 'package:furry_trips_test/models/user_models.dart';
import 'package:furry_trips_test/screens/profile_screen.dart';
import 'package:furry_trips_test/screens/trips_screen.dart';
import 'package:furry_trips_test/splash_screen/splash_screen.dart';

class DrawerScreen extends StatefulWidget {
  const DrawerScreen({super.key});

  @override
  State<DrawerScreen> createState() => _DrawerScreenState();
}

class _DrawerScreenState extends State<DrawerScreen> {
  String? profileImageUrl;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (firebaseAuth.currentUser == null) return;

    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseAuth.currentUser!.uid)
          .get();

      if (userDoc.exists && mounted) {
        final data = userDoc.data() as Map<String, dynamic>?;
        setState(() {
          profileImageUrl = data?['profileImageUrl'];
          isLoading = false;
        });
      } else {
        setState(() {
          isLoading = false;
        });
      }
    } catch (e) {
      print("Error loading user data in drawer: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      child: Drawer(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFD6C0B3), // Warm beige
                const Color(0xFFCFAB8D), // Soft tan
                const Color(0xFFD29F80), // Warm peach
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 50, 30, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // User Profile Section
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profile Avatar with loading state
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6F4E37), // Rich coffee brown
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFF5E6D3), // Cream border
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6F4E37).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        image: profileImageUrl != null
                            ? DecorationImage(
                                image: NetworkImage(profileImageUrl!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(
                                color: Color(0xFFF5E6D3), // Cream loading color
                                strokeWidth: 2,
                              ),
                            )
                          : (profileImageUrl == null
                                ? const Icon(
                                    Icons
                                        .pets, // Changed to pets icon for pet theme
                                    color: Color(0xFFF5E6D3), // Cream color
                                    size: 35,
                                  )
                                : null),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      userModelsCurrentInfo?.name ?? "Pet Parent",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: Color(0xFF6F4E37), // Rich coffee brown
                        fontFamily: 'Georgia',
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () async {
                        // Navigate to ProfileScreen and refresh data when returning
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) => const ProfileScreen(),
                          ),
                        );

                        // Refresh user data when returning from profile screen
                        if (mounted) {
                          _loadUserData();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF6F4E37,
                          ).withOpacity(0.1), // Subtle background
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: const Color(0xFF6F4E37).withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: const Text(
                          "Edit Profile 🐾",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Color(0xFF6F4E37), // Rich coffee brown
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Menu Items Section
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Decorative divider
                    Container(
                      width: 50,
                      height: 2,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6F4E37).withOpacity(0.3),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    const SizedBox(height: 20),
                    GestureDetector(
                      onTap: () {
                        // Navigate to trips screen
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (c) => const TripsScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFF5E6D3,
                          ).withOpacity(0.7), // Cream background
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFD29F80), // Warm peach border
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF6F4E37).withOpacity(0.1),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.pets,
                              color: Color(0xFF6F4E37), // Rich coffee brown
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Your Trips",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: Color(0xFF6F4E37), // Rich coffee brown
                                fontFamily: 'Georgia',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            backgroundColor: const Color(
                              0xFFF5E6D3,
                            ), // Cream background
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: const Color(
                                  0xFFD29F80,
                                ), // Warm peach border
                                width: 2,
                              ),
                            ),
                            title: Text(
                              "Logout",
                              style: TextStyle(
                                color: const Color(
                                  0xFF6F4E37,
                                ), // Rich coffee brown
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Georgia',
                              ),
                            ),
                            content: Text(
                              "Are you sure you want to log out?\n\n🐾 Thanks for using Furry Trips!",
                              style: TextStyle(
                                color: const Color(0xFF6F4E37).withOpacity(0.8),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF6F4E37),
                                ),
                                child: const Text("Cancel"),
                              ),
                              ElevatedButton(
                                onPressed: () async {
                                  await FirebaseAuth.instance.signOut();
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(
                                      builder: (c) => const SplashScreen(),
                                    ),
                                    (route) => false,
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(
                                    0xFFD29F80,
                                  ), // Warm peach
                                  foregroundColor: const Color(0xFF6F4E37),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text("Logout"),
                              ),
                            ],
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFE8B4A0,
                          ).withOpacity(0.3), // Soft peachy background
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: const Color(0xFFD29F80).withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.logout,
                              color: Color(0xFFB85C38), // Slightly darker peach
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              "Logout",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                color: Color(
                                  0xFFB85C38,
                                ), // Slightly darker peach
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
