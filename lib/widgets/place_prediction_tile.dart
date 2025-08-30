import 'package:flutter/material.dart';
// import 'package:furry_cab/Assistants/request_assistant.dart';
// import 'package:furry_cab/global/global.dart';
// import 'package:furry_cab/global/map_key.dart';
// import 'package:furry_cab/info_Handler/app_info.dart';
// import 'package:furry_cab/models/directions.dart';
// import 'package:furry_cab/models/predicted_places.dart';
// import 'package:furry_cab/widgets/progress_dialog.dart';
import 'package:furry_trips_test/Assistants/request_assistant.dart';
import 'package:furry_trips_test/global/global.dart';
import 'package:furry_trips_test/global/map_key.dart';
import 'package:furry_trips_test/info_handler/app_info.dart';
import 'package:furry_trips_test/models/directions.dart';
import 'package:furry_trips_test/models/predicted_places.dart';
import 'package:furry_trips_test/widgets/progress_dialog.dart';
import 'package:provider/provider.dart';

class PlacePredictionTileDesign extends StatefulWidget {
  final PredictedPlaces? predictedPlaces;
  PlacePredictionTileDesign({this.predictedPlaces});

  @override
  State<PlacePredictionTileDesign> createState() =>
      _PlacePredictionTileDesignState();
}

class _PlacePredictionTileDesignState extends State<PlacePredictionTileDesign> {
  Future<void> getPlaceDirectionDetails(
    String? placeId,
    BuildContext context,
  ) async {
    // Store the parent context to use for popping the screen
    final parentContext = context;

    // Show progress dialog
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => ProgressDialog(
        message: "Setting up your pet's destination 🐾 Please wait...",
      ),
    );

    String placeDirectionDetailsUrl =
        "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=$mapKey";

    var responseApi = await RequestAssistant.receiveRequest(
      placeDirectionDetailsUrl,
    );

    // Dismiss the progress dialog using the dialog's context
    Navigator.pop(context);

    if (responseApi == "Error Occurred") {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        const SnackBar(content: Text('Failed to load destination details 😿')),
      );
      return;
    }

    print("Place Details Response: $responseApi");

    if (responseApi["status"] == "OK") {
      Directions directions = Directions();
      directions.locationName = responseApi["result"]["name"];
      directions.locationId = placeId;
      directions.locationLatitude =
          responseApi["result"]["geometry"]["location"]["lat"];
      directions.locationLongitude =
          responseApi["result"]["geometry"]["location"]["lng"];

      Provider.of<AppInfo>(
        parentContext,
        listen: false,
      ).updateDropOffLocationAddress(directions);

      setState(() {
        userDropOffAddress = directions.locationName!;
      });

      // Use parentContext to pop the screen and return "obtainedDropOff"
      Navigator.pop(parentContext, "obtainedDropOff");
    } else {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        SnackBar(
          content: Text(
            'API Error: ${responseApi["status"] ?? "Unknown error"}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () {
        getPlaceDirectionDetails(widget.predictedPlaces!.place_id, context);
      },
      child: Padding(
        padding: EdgeInsets.all(8.0),
        child: Row(
          children: [
            Icon(Icons.add_location, color: Colors.green),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.predictedPlaces!.main_text ??
                        widget.predictedPlaces!.description ??
                        "Unknown place",
                    style: TextStyle(fontSize: 16, color: Colors.blueAccent),
                  ),
                  Text(
                    widget.predictedPlaces!.secondary_text ?? "",
                    style: TextStyle(fontSize: 16, color: Colors.blueAccent),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
