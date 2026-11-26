import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import '../models/workout.dart';
import '../services/db_service.dart';

/// RF-06: consulta de historial y estadísticas acumuladas.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Workout>> _future = DbService.instance.getAll();

  void _reload() => setState(() => _future = DbService.instance.getAll());

  String _dur(int s) => '${s ~/ 60} min ${s % 60} s';

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: FutureBuilder<List<Workout>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('No se pudo leer el historial'));
          }
          final list = snap.data ?? [];
          if (list.isEmpty) {
            return const Center(child: Text('Aún no hay entrenamientos'));
          }
          final totalSteps = list.fold<int>(0, (a, w) => a + w.steps);
          final totalKm = list.fold<double>(0, (a, w) => a + w.distanceM) / 1000;
          return Column(
            children: [
              Card(
                margin: const EdgeInsets.all(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _Stat('${list.length}', 'Sesiones'),
                      _Stat('$totalSteps', 'Pasos'),
                      _Stat(totalKm.toStringAsFixed(2), 'Km'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final w = list[i];
                    return Dismissible(
                      key: ValueKey(w.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) async {
                        await DbService.instance.delete(w.id!);
                        _reload();
                      },
                      child: ListTile(
                        leading: const Icon(Icons.directions_run),
                        title: Text(df.format(w.date)),
                        subtitle: Text(
                            '${_dur(w.durationSec)} • ${w.steps} pasos • '
                                '${(w.distanceM / 1000).toStringAsFixed(2)} km'),
                        trailing: const Icon(Icons.map),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => RouteDetailScreen(workout: w))),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat(this.value, this.label);

  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: Theme.of(context).textTheme.headlineSmall),
    Text(label),
  ]);
}

class RouteDetailScreen extends StatelessWidget {
  final Workout workout;
  const RouteDetailScreen({super.key, required this.workout});

  @override
  Widget build(BuildContext context) {
    final route = workout.route;
    return Scaffold(
      appBar: AppBar(title: const Text('Ruta del entrenamiento')),
      body: route.isEmpty
          ? const Center(child: Text('Este entrenamiento no tiene ruta GPS'))
          : FlutterMap(
        options: MapOptions(
          initialCenter: route.first,
          initialZoom: 16,
          initialCameraFit: route.length >= 2
              ? CameraFit.coordinates(
              coordinates: route, padding: const EdgeInsets.all(40))
              : null,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.fitness',
          ),
          PolylineLayer(polylines: [
            Polyline(points: route, strokeWidth: 5, color: Colors.black12),
          ]),
          MarkerLayer(markers: [
            Marker(
                point: route.first,
                width: 30,
                height: 30,
                child: const Icon(Icons.flag, color: Colors.green)),
            Marker(
                point: route.last,
                width: 30,
                height: 30,
                child: const Icon(Icons.location_on, color: Colors.red)),
          ]),
        ],
      ),
    );
  }
}