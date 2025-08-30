import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
// import 'package:furry_cab/models/direction_details_info.dart';
// import 'package:furry_cab/models/user_models.dart';
import 'package:furry_trips_test/models/direction_details_info.dart';
import 'package:furry_trips_test/models/driver_Data.dart';
import 'package:furry_trips_test/models/user_models.dart';
import 'package:geolocator/geolocator.dart';

final FirebaseAuth firebaseAuth = FirebaseAuth.instance;
User? currentUser;
StreamSubscription<Position>? streamSubscriptionPosition;
StreamSubscription<Position>? streamSubscriptionDriverLivePosition;

UserModels? userModelsCurrentInfo;

Position? driverCurrentPosition;

DirectionDetailsInfo? tripDirectionDetailsInfo;

String userDropOffAddress = "";

DriverData onlineDriver = DriverData();

String driverVehicleType = "";
String driverVehicleDetails = "";
