import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:furry_trips_test/resources/auth_methods.dart';
import 'package:furry_trips_test/screens/driver.dart';
import 'package:furry_trips_test/screens/login_screen.dart';
import 'package:furry_trips_test/screens/main_page.dart';
import 'package:furry_trips_test/screens/registration_screen.dart';
import 'package:furry_trips_test/tabPages/driver_home_tab.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final AuthMethods _authMethods = AuthMethods();

  void startTimer() {
    Timer(const Duration(seconds: 1), () async {
      // Check if a user is logged in
      User? currentUser = _authMethods.getCurrentUser();

      if (currentUser != null) {
        // User is logged in, fetch their details
        Map<String, dynamic>? userData = await _authMethods.getUserDetails(
          currentUser.uid,
        );
        if (userData != null && userData['role'] != null) {
          // Navigate based on role
          if (userData['role'] == 'driver') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (c) => const DriverHomeTab()),
            );
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (c) => const MainPage()),
            );
          }
        } else {
          // Handle error fetching user details
          Fluttertoast.showToast(msg: "Error fetching user data");
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (c) => const LoginScreen()),
          );
        }
      } else {
        // No user logged in, navigate to LoginScreen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (c) => const LoginScreen()),
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    startTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(
          'FurryCab',
          style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
