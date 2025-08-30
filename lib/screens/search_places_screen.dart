import 'package:flutter/material.dart';
import 'package:furry_trips_test/Assistants/request_assistant.dart';
import 'package:furry_trips_test/global/map_key.dart';
import 'dart:async';

import 'package:furry_trips_test/models/predicted_places.dart';
import 'package:furry_trips_test/widgets/place_prediction_tile.dart';

class SearchPlacesScreen extends StatefulWidget {
  const SearchPlacesScreen({super.key});

  @override
  State<SearchPlacesScreen> createState() => _SearchPlacesScreenState();
}

class _SearchPlacesScreenState extends State<SearchPlacesScreen> {
  List<PredictedPlaces> placesPredictedList = [];
  Timer? _debounce;

  void findPlacetoCompleteSearch(String inputText) async {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      if (inputText.length > 1) {
        String urlAutoCompleteSearch =
            "https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$inputText&key=$mapKey&components=country:LK&types=geocode&language=en";

        var responseAutoCompleteSearch = await RequestAssistant.receiveRequest(
          urlAutoCompleteSearch,
        );

        if (responseAutoCompleteSearch == "Error Occured") {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to load place suggestions')),
          );
          return;
        }

        if (responseAutoCompleteSearch["status"] == "OK") {
          var placePredictions =
              responseAutoCompleteSearch["predictions"] as List;

          var placePredictionList = placePredictions
              .map((jsonData) {
                try {
                  return PredictedPlaces.fromJson(jsonData);
                } catch (e) {
                  print("Error parsing prediction: $e");
                  return null;
                }
              })
              .where((element) => element != null && element.place_id != null)
              .cast<PredictedPlaces>()
              .toList();

          setState(() {
            placesPredictedList = placePredictionList;
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'API Error: ${responseAutoCompleteSearch["status"] ?? "Unknown error"}',
              ),
            ),
          );
        }
      } else {
        setState(() {
          placesPredictedList = [];
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Bohemian-inspired colors
    const Color background = Color(0xFFFFF8F0); // Cream
    const Color primary = Color(0xFFB66E41); // Terracotta
    const Color accent = Color(0xFF4B8773); // Teal
    const Color inputBg = Color(0xFFEADBC8); // Light earthy tone
    const Color hintColor = Color(0xFF77685D);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: primary,
          leading: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Icon(Icons.pets, color: Colors.white),
          ),
          title: const Text(
            "Where to, furry friend?",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          elevation: 0.0,
        ),
        body: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: inputBg,
                boxShadow: [
                  BoxShadow(
                    color: Colors.brown.shade100,
                    blurRadius: 6,
                    spreadRadius: 1,
                    offset: const Offset(0.5, 0.5),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, color: accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        onChanged: findPlacetoCompleteSearch,
                        style: const TextStyle(color: Colors.brown),
                        decoration: InputDecoration(
                          hintText: "Search for a cozy spot...",
                          hintStyle: TextStyle(color: hintColor),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            placesPredictedList.isNotEmpty
                ? Expanded(
                    child: ListView.separated(
                      itemCount: placesPredictedList.length,
                      itemBuilder: (context, index) {
                        return PlacePredictionTileDesign(
                          predictedPlaces: placesPredictedList[index],
                        );
                      },
                      separatorBuilder: (context, index) =>
                          Divider(height: 0, color: accent.withOpacity(0.3)),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      placesPredictedList.isEmpty && _debounce != null
                          ? "No results found 🐾"
                          : "Start typing to find pawsome places 🐶",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: hintColor,
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
