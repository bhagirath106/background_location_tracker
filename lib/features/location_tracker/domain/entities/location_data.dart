import 'package:equatable/equatable.dart';

class LocationData extends Equatable {
  final int? id;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double accuracy;

  const LocationData({
    this.id,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.accuracy,
  });

  @override
  List<Object?> get props => [id, latitude, longitude, timestamp, accuracy];
}
