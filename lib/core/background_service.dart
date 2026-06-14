import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import '../features/location_tracker/data/datasources/location_local_data_source.dart';
import '../features/location_tracker/data/models/location_model.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'my_foreground',
      initialNotificationTitle: 'Location Tracker',
      initialNotificationContent: 'Initializing...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  // 1. Crucial for background isolates
  DartPluginRegistrant.ensureInitialized();

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // 2. Start as foreground immediately on Android to avoid crashes
  if (service is AndroidServiceInstance) {
    service.setAsForegroundService();
  }

  // Use a local variable for the data source to ensure it's isolate-safe
  final localDataSource = LocationLocalDataSourceImpl();
  DateTime? lastSavedTime;

  // 3. Periodic timer for tracking
  Timer.periodic(const Duration(seconds: 15), (timer) async {
    try {
      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          service.setForegroundNotificationInfo(
            title: "Location Tracker Active",
            content:
                "Last update: ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}",
          );
        }
      }

      // 4. Wrap everything in try-catch to prevent isolate crashes
      final now = DateTime.now();

      // Check minute-diff logic
      if (lastSavedTime != null) {
        if (now.year == lastSavedTime!.year &&
            now.month == lastSavedTime!.month &&
            now.day == lastSavedTime!.day &&
            now.hour == lastSavedTime!.hour &&
            now.minute == lastSavedTime!.minute) {
          return;
        }
      }

      // Check status
      bool isEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      );

      final locationModel = LocationModel(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: now,
        accuracy: position.accuracy,
      );

      // 5. Database writing
      await localDataSource.cacheLocation(locationModel);
      lastSavedTime = now;

      service.invoke('update', {
        "latitude": position.latitude,
        "longitude": position.longitude,
      });
    } catch (e) {
      debugPrint("Background Isolate Error: $e");
    }
  });
}
