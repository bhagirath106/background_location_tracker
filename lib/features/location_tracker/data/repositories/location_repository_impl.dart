import '../../domain/entities/location_data.dart';
import '../../domain/repositories/location_repository.dart';
import '../datasources/battery_remote_data_source.dart';
import '../datasources/location_local_data_source.dart';
import '../models/location_model.dart';

class LocationRepositoryImpl implements LocationRepository {
  final LocationLocalDataSource localDataSource;
  final BatteryRemoteDataSource batteryDataSource;

  LocationRepositoryImpl({
    required this.localDataSource,
    required this.batteryDataSource,
  });

  @override
  Future<void> saveLocation(LocationData location) async {
    await localDataSource.cacheLocation(LocationModel.fromEntity(location));
  }

  @override
  Future<List<LocationData>> getAllLocations() async {
    return await localDataSource.getLastLocations();
  }

  @override
  Future<int> getBatteryLevel() async {
    return await batteryDataSource.getBatteryLevel();
  }
}
