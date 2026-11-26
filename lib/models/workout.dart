import 'dart:convert';
import 'package:latlong2/latlong.dart';

class Workout {
  final int? id;
  final DateTime date;
  final int durationSec;
  final int steps;
  final double distanceM;
  final List<LatLng> route;

  const Workout({
    this.id,
    required this.date,
    required this.durationSec,
    required this.steps,
    required this.distanceM,
    required this.route,
  });

  Map<String, dynamic> toMap() => {
    'date': date.toIso8601String(),
    'duration_sec': durationSec,
    'steps': steps,
    'distance_m': distanceM,
    'route': jsonEncode(route.map((p) => [p.latitude, p.longitude]).toList()),
  };

  factory Workout.fromMap(Map<String, dynamic> m) {
    final raw = jsonDecode(m['route'] as String) as List;
    return Workout(
      id: m['id'] as int,
      date: DateTime.parse(m['date'] as String),
      durationSec: m['duration_sec'] as int,
      steps: m['steps'] as int,
      distanceM: (m['distance_m'] as num).toDouble(),
      route: raw
          .map((e) => LatLng((e[0] as num).toDouble(), (e[1] as num).toDouble()))
          .toList(),
    );
  }
}