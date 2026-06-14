import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../bloc/location_bloc.dart';
import '../bloc/location_event.dart';
import '../bloc/location_state.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Background Location Tracker'),
        actions: [
          BlocBuilder<LocationBloc, LocationState>(
            builder: (context, state) {
              if (state is LocationLoaded) {
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      const Icon(Icons.battery_std),
                      Text('${state.batteryLevel}%'),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: BlocBuilder<LocationBloc, LocationState>(
        builder: (context, state) {
          if (state is LocationLoading) {
            return const Center(child: CircularProgressIndicator());
          } else if (state is LocationLoaded) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: state.isTracking
                            ? null
                            : () => context.read<LocationBloc>().add(
                                StartTracking(),
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                        child: const Text(
                          'START',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: !state.isTracking
                            ? null
                            : () {
                                context.read<LocationBloc>().add(
                                  StopTracking(),
                                );
                                context.read<LocationBloc>().add(
                                  LoadLocations(),
                                );
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        child: const Text(
                          'STOP',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                const Text(
                  'Recorded Locations',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Expanded(
                  child: state.locations.isEmpty
                      ? const Center(child: Text('No locations recorded yet.'))
                      : ListView.builder(
                          itemCount: state.locations.length,
                          itemBuilder: (context, index) {
                            final loc = state.locations[index];
                            return ListTile(
                              leading: const Icon(Icons.location_on),
                              title: Text(
                                'Lat: ${loc.latitude.toStringAsFixed(4)}, Long: ${loc.longitude.toStringAsFixed(4)}',
                              ),
                              subtitle: Text(
                                'Accuracy: ${loc.accuracy.toStringAsFixed(1)}m',
                              ),
                              trailing: Text(
                                DateFormat('HH:mm:ss').format(loc.timestamp),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          } else if (state is LocationError) {
            return Center(child: Text('Error: ${state.message}'));
          }
          return const Center(child: Text('Press START to track location'));
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.read<LocationBloc>().add(LoadLocations()),
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
