import 'package:cloud_firestore/cloud_firestore.dart';

class UserModels {
  String? phone;
  String? name;
  String? id;
  String? email;
  String? role;
  String? vehicleModel;
  String? vehicleColor;
  String? vehicleNumber;
  String? vehicleType;
  String? profileImageUrl;

  UserModels({
    this.phone,
    this.name,
    this.id,
    this.email,
    this.role,
    this.vehicleModel,
    this.vehicleColor,
    this.vehicleNumber,
    this.vehicleType,
    this.profileImageUrl,
  });

  // Factory constructor to create UserModels from Firestore DocumentSnapshot
  factory UserModels.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    return UserModels(
      id: doc.id,
      phone:
          data?['phone'] ??
          data?['number'], // Support both 'phone' and 'number' fields
      name:
          data?['name'] ??
          data?['username'], // Support both 'name' and 'username'
      email: data?['email'],
      role: data?['role'],
      vehicleModel: data?['vehicleModel'],
      vehicleColor: data?['vehicleColor'],
      vehicleNumber: data?['vehicleNumber'],
      vehicleType: data?['vehicleType'],
      profileImageUrl: data?['profileImageUrl'],
    );
  }
}
