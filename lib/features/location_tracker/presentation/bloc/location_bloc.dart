import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../domain/usecases/get_all_locations.dart';
import '../../domain/usecases/get_battery_level.dart';
import 'location_event.dart';
import 'location_state.dart';

class LocationBloc extends Bloc<LocationEvent, LocationState> {
  final GetAllLocations getAllLocations;
  final GetBatteryLevel getBatteryLevel;
  Timer? _batteryTimer;

  LocationBloc({required this.getAllLocations, required this.getBatteryLevel})
    : super(LocationInitial()) {
    on<StartTracking>(_onStartTracking);
    on<StopTracking>(_onStopTracking);
    on<LoadLocations>(_onLoadLocations);
    on<LoadBatteryLevel>(_onLoadBatteryLevel);

    _startBatteryUpdates();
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
    try {
      final service = FlutterBackgroundService();
      bool started = await service.startService();
      if (started) {
        if (state is LocationLoaded) {
          emit((state as LocationLoaded).copyWith(isTracking: true));
        } else {
          add(LoadLocations());
        }
      } else {
        emit(LocationError("Could not start background service."));
      }
    } catch (e) {
      emit(LocationError("Failed to start tracking: $e"));
    }
  }

  Future<void> _onStopTracking(
    StopTracking event,
    Emitter<LocationState> emit,
  ) async {
    final service = FlutterBackgroundService();
    service.invoke("stopService");
    if (state is LocationLoaded) {
      emit((state as LocationLoaded).copyWith(isTracking: false));
    }
  }

  Future<void> _onLoadLocations(
    LoadLocations event,
    Emitter<LocationState> emit,
  ) async {
    emit(LocationLoading());
    try {
      final locations = await getAllLocations.execute();
      final battery = await getBatteryLevel.execute();
      final isTracking = await FlutterBackgroundService().isRunning();
      emit(
        LocationLoaded(
          locations: locations,
          batteryLevel: battery,
          isTracking: isTracking,
        ),
      );
    } catch (e) {
      emit(LocationError(e.toString()));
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
    return super.close();
  }
}
