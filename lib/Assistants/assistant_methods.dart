import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:furry_trips_test/Assistants/request_assistant.dart';
import 'package:furry_trips_test/global/global.dart';
import 'package:furry_trips_test/global/map_key.dart';
import 'package:furry_trips_test/info_handler/app_info.dart';
import 'package:furry_trips_test/models/direction_details_info.dart';
import 'package:furry_trips_test/models/directions.dart';
import 'package:furry_trips_test/models/user_models.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

class AssistantMethods {
  static Future<void> readCurrentOnlineUserInfo() async {
    currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      print("No current user found");
      return;
    }

    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(currentUser!.uid)
          .get();

      if (doc.exists) {
        userModelsCurrentInfo = UserModels.fromDocument(doc);
        print("User data fetched: ${userModelsCurrentInfo!.name}, ${userModelsCurrentInfo!.email}");
      } else {
        print("No user document found for UID: ${currentUser!.uid}");
      }
    } catch (e) {
      print("Error fetching user data from Firestore: $e");
    }
  }

  static Future<String> searchAddessForGeographicCoOrdinates(
    Position position,
    context,
  ) async {
    String apiUrl =
        "https://maps.googleapis.com/maps/api/geocode/json?latlng=${position.latitude},${position.longitude}&key=$mapKey";
    String humanReadableAddress = "";

    var requestResponse = await RequestAssistant.receiveRequest(apiUrl);

    if (requestResponse != "Error Occurred") {
      if (requestResponse["results"] != null &&
          requestResponse["results"].isNotEmpty) {
        humanReadableAddress =
            requestResponse["results"][0]["formatted_address"];

        Directions userPickUpAddress = Directions();
        userPickUpAddress.locationLatitude = position.latitude;
        userPickUpAddress.locationLongitude = position.longitude;
        userPickUpAddress.locationName = humanReadableAddress;

        Provider.of<AppInfo>(
          context,
          listen: false,
        ).updatePickUpLocationAddress(userPickUpAddress);
      }
    }

    return humanReadableAddress;
  }

  static Future<DirectionDetailsInfo?>
      obtainOriginalToDestinationDirectionDetails(
    LatLng originPosition,
    LatLng destinationPosition,
  ) async {
    String urlOriginalToDestinationDirectionDetails =
        "https://maps.googleapis.com/maps/api/directions/json?origin=${originPosition.latitude},${originPosition.longitude}&destination=${destinationPosition.latitude},${destinationPosition.longitude}&key=$mapKey";

    print(
      "Requesting Directions API: $urlOriginalToDestinationDirectionDetails",
    );

    var responseDirectionApi = await RequestAssistant.receiveRequest(
      urlOriginalToDestinationDirectionDetails,
    );

    if (responseDirectionApi == "Error Occurred") {
      print("Error fetching directions: $responseDirectionApi");
      return null;
    }

    try {
      if (responseDirectionApi["status"] != "OK" ||
          responseDirectionApi["routes"] == null ||
          responseDirectionApi["routes"].isEmpty) {
        print(
          "Invalid Directions API response: ${responseDirectionApi["status"]}",
        );
        return null;
      }

      DirectionDetailsInfo directionDetailsInfo = DirectionDetailsInfo();
      directionDetailsInfo.e_points =
          responseDirectionApi["routes"][0]["overview_polyline"]["points"];
      directionDetailsInfo.distance_text =
          responseDirectionApi["routes"][0]["legs"][0]["distance"]["text"];
      directionDetailsInfo.distance_value =
          responseDirectionApi["routes"][0]["legs"][0]["distance"]["value"];
      directionDetailsInfo.duration_text =
          responseDirectionApi["routes"][0]["legs"][0]["duration"]["text"];
      directionDetailsInfo.duration_value =
          responseDirectionApi["routes"][0]["legs"][0]["duration"]["value"];

      return directionDetailsInfo;
    } catch (e) {
      print("Error parsing directions response: $e");
      return null;
    }
  }

  static double calculateFareAmountFromOriginToDestination(
    DirectionDetailsInfo directionDetailsInfo,
  ) {
    double timeTravelledFareAmountPerMinute =
        (directionDetailsInfo.duration_value! / 60) * 0.1;
    double distanceTravelledFareAmountPerKilometer =
        (directionDetailsInfo.distance_value! / 1000) * 0.1;

    double totalFareAmount =
        timeTravelledFareAmountPerMinute +
        distanceTravelledFareAmountPerKilometer;
    return double.parse(totalFareAmount.toStringAsFixed(1));
  }
}