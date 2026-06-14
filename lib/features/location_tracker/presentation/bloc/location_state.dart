import 'package:equatable/equatable.dart';
import '../../domain/entities/location_data.dart';

abstract class LocationState extends Equatable {
  @override
  List<Object?> get props => [];
}

class LocationInitial extends LocationState {}

class LocationLoading extends LocationState {}

class LocationLoaded extends LocationState {
  final List<LocationData> locations;
  final int batteryLevel;
  final bool isTracking;

  LocationLoaded({
    required this.locations,
    required this.batteryLevel,
    required this.isTracking,
  });

  @override
  List<Object?> get props => [locations, batteryLevel, isTracking];

  LocationLoaded copyWith({
    List<LocationData>? locations,
    int? batteryLevel,
    bool? isTracking,
  }) {
    return LocationLoaded(
      locations: locations ?? this.locations,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isTracking: isTracking ?? this.isTracking,
    );
  }
}

class LocationError extends LocationState {
  final String message;

  LocationError(this.message);

  @override
  List<Object> get props => [message];
}
