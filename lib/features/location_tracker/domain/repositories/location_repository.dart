import '../entities/location_data.dart';

abstract class LocationRepository {
  Future<void> saveLocation(LocationData location);
  Future<List<LocationData>> getAllLocations();
  Future<int> getBatteryLevel();
}
