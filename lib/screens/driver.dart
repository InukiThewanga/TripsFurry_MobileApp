import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:furry_trips_test/resources/auth_methods.dart';
import 'package:furry_trips_test/screens/login_screen.dart';

class DriverHome extends StatelessWidget {
  const DriverHome({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthMethods _authMethods = AuthMethods();

    return Scaffold(
      appBar: AppBar(
        title: const Text('FurryCab - Driver'),
        backgroundColor: const Color(0xFFB46B3F),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Welcome, Driver!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF5D3A00),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: const Color(0xFFB46B3F),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                minimumSize: const Size(200, 50),
              ),
              onPressed: () async {
                String result = await _authMethods.signOut();
                if (result == "Success") {
                  Fluttertoast.showToast(msg: "Successfully signed out");
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (c) => const LoginScreen()),
                  );
                } else {
                  Fluttertoast.showToast(msg: "Error signing out: $result");
                }
              },
              child: const Text(
                "Sign Out",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
