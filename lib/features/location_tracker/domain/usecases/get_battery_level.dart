import '../repositories/location_repository.dart';

class GetBatteryLevel {
  final LocationRepository repository;

  GetBatteryLevel(this.repository);

  Future<int> execute() async {
    return await repository.getBatteryLevel();
  }
}
