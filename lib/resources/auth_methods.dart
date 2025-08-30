import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthMethods {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Sign up user
  Future<String> signUpUser({
    required String email,
    required String password,
    required String name,
    required String number,
    required String role,
    String? vehicleModel,
    String? vehicleColor,
    String? vehicleNumber,
    String? vehicleType,
  }) async {
    String res = "Some error occurred";
    try {
      UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Prepare user data to store in Firestore
      Map<String, dynamic> userData = {
        'name': name,
        'uid': cred.user!.uid,
        'email': email,
        'phone': number, // Also save as 'phone' for consistency
        'number': number,
        'role': role,
        'created_at': FieldValue.serverTimestamp(),
      };
      
      // Add vehicle details only if the role is 'driver'
      if (role == 'driver') {
        userData.addAll({
          'vehicleModel': vehicleModel,
          'vehicleColor': vehicleColor,
          'vehicleNumber': vehicleNumber,
          'vehicleType': vehicleType,
          'isPetFriendly': true, // All vehicles are pet-friendly in this app
          'status': 'active', // Driver status
        });
      }

      await _firestore.collection('users').doc(cred.user!.uid).set(userData);

      res = "Success";
    } catch (err) {
      res = err.toString();
    }
    return res;
  }

  // Login user
  Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(cred.user!.uid)
          .get();

      return {
        'status': 'Success',
        'role': userDoc['role'],
        'uid': cred.user!.uid,
      };
    } catch (err) {
      return {'status': err.toString(), 'role': null, 'uid': null};
    }
  }

  // Get current user
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  // Get user details
  Future<Map<String, dynamic>?> getUserDetails(String uid) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection('users')
          .doc(uid)
          .get();
      return doc.data() as Map<String, dynamic>?;
    } catch (e) {
      return null;
    }
  }

  // Sign out
  Future<String> signOut() async {
    try {
      await _auth.signOut();
      return "Success";
    } catch (err) {
      return err.toString();
    }
  }
}
