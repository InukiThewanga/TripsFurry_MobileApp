class PredictedPlaces {
  String? place_id;
  String? main_text;
  String? secondary_text;
  String? description;

  PredictedPlaces({
    this.place_id,
    this.main_text,
    this.secondary_text,
    this.description,
  });

  factory PredictedPlaces.fromJson(Map<String, dynamic> jsonData) {
    final structuredFormatting = jsonData["structured_formatting"] as Map<String, dynamic>?;

    return PredictedPlaces(
      place_id: jsonData["place_id"] as String?,
      main_text: structuredFormatting != null
          ? structuredFormatting["main_text"] as String? ?? jsonData["description"] as String?
          : jsonData["description"] as String?,
      secondary_text: structuredFormatting != null
          ? structuredFormatting["secondary_text"] as String? ?? ''
          : '',
      description: jsonData["description"] as String?,
    );
  }
}