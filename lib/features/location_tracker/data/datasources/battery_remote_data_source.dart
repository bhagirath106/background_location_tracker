import 'package:flutter/services.dart';

abstract class BatteryRemoteDataSource {
  Future<int> getBatteryLevel();
}

class BatteryRemoteDataSourceImpl implements BatteryRemoteDataSource {
  static const platform = MethodChannel(
    'com.example.background_location_tracker/battery',
  );

  @override
  Future<int> getBatteryLevel() async {
    try {
      final int result = await platform.invokeMethod('getBatteryLevel');
      return result;
    } on PlatformException catch (_) {
      return -1;
    }
  }
}
