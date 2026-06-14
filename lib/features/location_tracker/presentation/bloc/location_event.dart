import 'package:equatable/equatable.dart';

abstract class LocationEvent extends Equatable {
  @override
  List<Object> get props => [];
}

class StartTracking extends LocationEvent {}

class StopTracking extends LocationEvent {}

class LoadLocations extends LocationEvent {}

class LoadBatteryLevel extends LocationEvent {}
