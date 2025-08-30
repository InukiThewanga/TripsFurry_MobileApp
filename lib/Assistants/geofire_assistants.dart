import 'package:furry_trips_test/models/active_nearby_available_drivers.dart';

class GeofireAssistants {
  static List<ActiveNearbyAvailableDrivers> activeNearByAvailableDriversList =
      [];

  static void deleteOfflineDriverFromList(String driverId) {
    int indexNumber = activeNearByAvailableDriversList.indexWhere(
      (element) => element.driverId == driverId,
    );
    activeNearByAvailableDriversList.removeAt(indexNumber);
  }

  static void updateActiveNearByDriverLoction(
    ActiveNearbyAvailableDrivers driverWhoMove,
  ) {
    int indexNumber = activeNearByAvailableDriversList.indexWhere(
      (element) => element.driverId == driverWhoMove.driverId,
    );
    activeNearByAvailableDriversList[indexNumber].locationLatitude =
        driverWhoMove.locationLatitude;
    activeNearByAvailableDriversList[indexNumber].locationLongitude =
        driverWhoMove.locationLongitude;
  }
}
