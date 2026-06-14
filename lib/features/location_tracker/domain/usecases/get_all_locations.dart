import '../entities/location_data.dart';
import '../repositories/location_repository.dart';

class GetAllLocations {
  final LocationRepository repository;

  GetAllLocations(this.repository);

  Future<List<LocationData>> execute() async {
    return await repository.getAllLocations();
  }
}
