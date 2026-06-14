import '../entities/location_data.dart';
import '../repositories/location_repository.dart';

class SaveLocation {
  final LocationRepository repository;

  SaveLocation(this.repository);

  Future<void> execute(LocationData location) async {
    return await repository.saveLocation(location);
  }
}
