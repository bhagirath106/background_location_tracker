import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../domain/usecases/get_all_locations.dart';
import '../../domain/usecases/get_battery_level.dart';
import 'location_event.dart';
import 'location_state.dart';

class LocationBloc extends Bloc<LocationEvent, LocationState> {
  final GetAllLocations getAllLocations;
  final GetBatteryLevel getBatteryLevel;
  Timer? _batteryTimer;
  StreamSubscription? _serviceSubscription;
  bool _isChangingState = false;
  bool _isStopping = false;
  Timer? _transitionTimer;

  LocationBloc({required this.getAllLocations, required this.getBatteryLevel})
    : super(LocationInitial()) {
    on<StartTracking>(_onStartTracking);
    on<StopTracking>(_onStopTracking);
    on<LoadLocations>(_onLoadLocations);
    on<LoadBatteryLevel>(_onLoadBatteryLevel);

    _startBatteryUpdates();
    _listenToServiceUpdates();
  }

  void _listenToServiceUpdates() {
    _serviceSubscription = FlutterBackgroundService().on('update').listen((
      event,
    ) {
      if (_isStopping) {
        debugPrint('LocationBloc: Ignoring update event while stopping.');
        return;
      }
      debugPrint(
        'LocationBloc: Received update from service. Disabling transition guard.',
      );
      _isChangingState = false;
      _transitionTimer?.cancel();
      add(LoadLocations());
    });
  }

  void _startBatteryUpdates() {
    _batteryTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      add(LoadBatteryLevel());
    });
  }

  Future<void> _onStartTracking(
    StartTracking event,
    Emitter<LocationState> emit,
  ) async {
    if (_isChangingState && !_isStopping) {
      debugPrint('LocationBloc: Already in a start transition. Ignoring.');
      return;
    }

    try {
      final service = FlutterBackgroundService();

      _isChangingState = true;
      _isStopping = false;
      _transitionTimer?.cancel();

      // Optimistically update the UI to show "Starting..."
      if (state is LocationLoaded) {
        emit((state as LocationLoaded).copyWith(isTracking: true));
      }

      debugPrint('LocationBloc: Starting background service...');
      bool started = await service.startService();

      // If we started stopping during the await, ignore this result
      if (_isStopping) {
        debugPrint(
          'LocationBloc: StartService finished but we are now in STOP mode. Aborting.',
        );
        return;
      }

      debugPrint('LocationBloc: Service start result: $started');

      if (started) {
        // Guard the state for 10 seconds while service initializes
        _transitionTimer = Timer(const Duration(seconds: 10), () {
          debugPrint('LocationBloc: Transition guard finished (Start)');
          _isChangingState = false;
          add(LoadLocations());
        });
      } else {
        _isChangingState = false;
        if (state is LocationLoaded) {
          emit((state as LocationLoaded).copyWith(isTracking: false));
        }
        emit(LocationError("Could not start background service."));
      }
    } catch (e) {
      if (!_isStopping) {
        _isChangingState = false;
        emit(LocationError("Failed to start tracking: $e"));
      }
    }
  }

  Future<void> _onStopTracking(
    StopTracking event,
    Emitter<LocationState> emit,
  ) async {
    if (_isStopping) {
      debugPrint('LocationBloc: Already in a stop transition. Ignoring.');
      return;
    }

    try {
      final service = FlutterBackgroundService();

      _isChangingState = true;
      _isStopping = true;
      _transitionTimer?.cancel();

      // Optimistically update the UI to show stopped
      if (state is LocationLoaded) {
        emit((state as LocationLoaded).copyWith(isTracking: false));
      }

      debugPrint('LocationBloc: Stopping background service...');
      service.invoke("stopService");

      // Guard the state for 15 seconds while service stops
      // We use a longer guard for stopping as it often takes more time to reflect in isRunning()
      _transitionTimer = Timer(const Duration(seconds: 15), () {
        debugPrint('LocationBloc: Transition guard finished (Stop)');
        _isChangingState = false;
        _isStopping = false;
        add(LoadLocations());
      });
    } catch (e) {
      _isChangingState = false;
      _isStopping = false;
      debugPrint("Error stopping service: $e");
    }
  }

  Future<void> _onLoadLocations(
    LoadLocations event,
    Emitter<LocationState> emit,
  ) async {
    // Only emit Loading if we have NO data yet to prevent blinking
    if (state is! LocationLoaded) {
      emit(LocationLoading());
    }

    try {
      final locations = await getAllLocations.execute();
      final battery = await getBatteryLevel.execute();

      debugPrint('LocationBloc: Loaded ${locations.length} locations from DB');

      bool isTracking;
      if (_isChangingState) {
        // If we are in transition, trust the optimistic state
        // _isStopping true means we want it to be false
        // _isStopping false (but _isChangingState true) means we want it to be true
        isTracking = !_isStopping;
        debugPrint(
          'LocationBloc: Still in transition, using optimistic isTracking: $isTracking',
        );
      } else {
        isTracking = await FlutterBackgroundService().isRunning();
        debugPrint('LocationBloc: Service isRunning check result: $isTracking');
      }

      emit(
        LocationLoaded(
          locations: locations,
          batteryLevel: battery,
          isTracking: isTracking,
        ),
      );
    } catch (e) {
      debugPrint("LocationBloc: Error in _onLoadLocations: $e");
    }
  }

  Future<void> _onLoadBatteryLevel(
    LoadBatteryLevel event,
    Emitter<LocationState> emit,
  ) async {
    if (state is LocationLoaded) {
      try {
        final battery = await getBatteryLevel.execute();
        emit((state as LocationLoaded).copyWith(batteryLevel: battery));
      } catch (_) {}
    }
  }

  @override
  Future<void> close() {
    _batteryTimer?.cancel();
    _transitionTimer?.cancel();
    _serviceSubscription?.cancel();
    return super.close();
  }
}
