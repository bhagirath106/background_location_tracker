import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import '../features/location_tracker/data/datasources/location_local_data_source.dart';
import '../features/location_tracker/data/models/location_model.dart';

import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  try {
    debugPrint('BackgroundService: Initializing notifications...');
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'my_foreground', // id
      'Location Tracker', // title
      description:
          'This channel is used for important notifications.', // description
      importance: Importance.low,
    );

    final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
        FlutterLocalNotificationsPlugin();

    if (Platform.isAndroid) {
      const initializationSettingsAndroid = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
      );

      debugPrint('BackgroundService: Initializing notifications plugin...');
      await flutterLocalNotificationsPlugin
          .initialize(settings: initializationSettings)
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () {
              debugPrint(
                'BackgroundService: Notification initialization timed out',
              );
              return false;
            },
          );

      debugPrint('BackgroundService: Requesting notification permissions...');
      flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    debugPrint('BackgroundService: Notifications initialized');

    debugPrint('BackgroundService: Configuring service...');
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
    debugPrint('BackgroundService: Service configured');
  } catch (e) {
    debugPrint('BackgroundService: Error during initialization: $e');
  }
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  debugPrint('Background Service: onStart initiated');

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  Timer? timer;
  service.on('stopService').listen((event) {
    debugPrint('Background Service: Received stopService command');
    timer?.cancel();
    service.stopSelf();
  });

  if (service is AndroidServiceInstance) {
    service.setAsForegroundService();
  }

  final localDataSource = LocationLocalDataSourceImpl();

  Future<void> trackLocation() async {
    try {
      debugPrint('Background Service: Attempting to get location...');
      final now = DateTime.now();

      bool isEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isEnabled) {
        debugPrint('Background Service: Location services disabled');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      debugPrint('Background Service: Current permission: $permission');

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint('Background Service: Permission denied');
        return;
      }

      debugPrint('Background Service: Getting current position...');
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
        ),
      ).timeout(const Duration(seconds: 20));

      debugPrint(
        'Background Service: Position found: Lat=${position.latitude}, Long=${position.longitude}, Acc=${position.accuracy}',
      );

      final locationModel = LocationModel(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: now,
        accuracy: position.accuracy,
      );

      debugPrint('Background Service: Caching location to DB...');
      await localDataSource.cacheLocation(locationModel);
      debugPrint('Background Service: Location cached successfully in DB');

      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          service.setForegroundNotificationInfo(
            title: "Location Tracker Active",
            content:
                "Recorded ${now.hour}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} - Lat: ${position.latitude.toStringAsFixed(2)}",
          );
        }
      }

      debugPrint('Background Service: Invoking update event to UI...');
      service.invoke('update', {
        "latitude": position.latitude,
        "longitude": position.longitude,
      });
      debugPrint('Background Service: Update event successfully invoked');
    } catch (e) {
      debugPrint("Background Service Error: $e");
    }
  }

  // Track immediately
  trackLocation();

  // Periodic timer
  timer = Timer.periodic(const Duration(seconds: 30), (timer) async {
    trackLocation();
  });
}
