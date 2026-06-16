import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'core/background_service.dart';
import 'features/location_tracker/data/datasources/battery_remote_data_source.dart';
import 'features/location_tracker/data/datasources/location_local_data_source.dart';
import 'features/location_tracker/data/repositories/location_repository_impl.dart';
import 'features/location_tracker/domain/usecases/get_all_locations.dart';
import 'features/location_tracker/domain/usecases/get_battery_level.dart';
import 'features/location_tracker/presentation/bloc/location_bloc.dart';
import 'features/location_tracker/presentation/bloc/location_event.dart';
import 'features/location_tracker/presentation/pages/home_page.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    debugPrint('Main: Widgets initialized');

    // Setup Dependency Injection
    final localDataSource = LocationLocalDataSourceImpl();
    final batteryDataSource = BatteryRemoteDataSourceImpl();
    final repository = LocationRepositoryImpl(
      localDataSource: localDataSource,
      batteryDataSource: batteryDataSource,
    );

    final getAllLocations = GetAllLocations(repository);
    final getBatteryLevel = GetBatteryLevel(repository);

    debugPrint('Main: Running MyApp');
    runApp(
      MyApp(getAllLocations: getAllLocations, getBatteryLevel: getBatteryLevel),
    );

    // Initialize Background Service AFTER runApp to avoid blocking splash screen
    _initializeBackgroundService();
  } catch (e, stack) {
    debugPrint('Main: Critical error: $e');
    debugPrint(stack.toString());
  }
}

Future<void> _initializeBackgroundService() async {
  try {
    debugPrint('Main: Initializing Background Service in background...');
    await initializeService();
    debugPrint('Main: Background Service initialization attempt finished');
  } catch (e) {
    debugPrint('Main: Error initializing background service: $e');
  }
}

class MyApp extends StatelessWidget {
  final GetAllLocations getAllLocations;
  final GetBatteryLevel getBatteryLevel;

  const MyApp({
    super.key,
    required this.getAllLocations,
    required this.getBatteryLevel,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LocationBloc(
        getAllLocations: getAllLocations,
        getBatteryLevel: getBatteryLevel,
      )..add(LoadLocations()),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Background Location Tracker',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          useMaterial3: true,
        ),
        home: const PermissionWrapper(child: HomePage()),
      ),
    );
  }
}

class PermissionWrapper extends StatefulWidget {
  final Widget child;
  const PermissionWrapper({super.key, required this.child});

  @override
  State<PermissionWrapper> createState() => _PermissionWrapperState();
}

class _PermissionWrapperState extends State<PermissionWrapper>
    with WidgetsBindingObserver {
  bool _granted = false;
  bool _isChecking = true;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  Future<void> _checkPermissions() async {
    setState(() => _isChecking = true);

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        _showErrorDialog(
          'Location Services Disabled',
          'Please enable location services (GPS) in your device settings to use this app.',
          onRetry: _checkPermissions,
        );
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          _showErrorDialog(
            'Permission Denied',
            'Location permission is required to track your movement.',
            onRetry: _checkPermissions,
          );
        }
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        _showErrorDialog(
          'Permission Permanently Denied',
          'Location permissions are permanently denied. Please enable them in app settings.',
          openSettings: true,
        );
      }
      return;
    }

    // Special check for Background Location (Always allow)
    if (permission != LocationPermission.always) {
      if (mounted) {
        _showBackgroundPermissionDialog();
      }
      return;
    }

    // If we reach here, permission is granted and location is on.
    // Close any open dialogs.
    if (_dialogOpen && mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      _dialogOpen = false;
    }

    if (mounted) {
      setState(() {
        _granted = true;
        _isChecking = false;
      });
    }
  }

  void _showBackgroundPermissionDialog() {
    if (_dialogOpen) return;
    _dialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Allow All The Time Required'),
        content: const Text(
          'This app collects location data to enable tracking even when the app is closed or not in use. '
          'Please select "Allow all the time" in the next screen.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Geolocator.openAppSettings();
            },
            child: const Text('OPEN SETTINGS'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(
    String title,
    String message, {
    VoidCallback? onRetry,
    bool openSettings = false,
  }) {
    if (_dialogOpen) return;
    _dialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          if (openSettings)
            TextButton(
              onPressed: () {
                Geolocator.openAppSettings();
              },
              child: const Text('OPEN SETTINGS'),
            )
          else
            TextButton(
              onPressed: () {
                _dialogOpen = false;
                Navigator.pop(context);
                if (onRetry != null) onRetry();
              },
              child: const Text('RETRY'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_granted) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isChecking) const CircularProgressIndicator(),
              const SizedBox(height: 20),
              Text(
                _isChecking ? 'Checking Permissions...' : 'Permission Required',
              ),
            ],
          ),
        ),
      );
    }
    return widget.child;
  }
}
