import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/permission_service.dart';
import '../services/tracking_service.dart';
import '../widgets/app_actions.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

/// Color de las tarjetas según el tema (semitransparente sobre la imagen).
Color _cardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xE61E1E1E)
        : const Color(0xE6FFFFFF);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final TrackingService _service = TrackingService();
  final MapController _mapController = MapController();
  LatLng? _lastCentered;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // RNF-01: pausar listeners al enviar la app a segundo plano.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _service.pauseListeners();
    } else if (state == AppLifecycleState.resumed) {
      _service.resumeListeners();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.dispose(); // cancela todos los streams
    super.dispose();
  }

  Future<void> _start() async {
    final ok = await PermissionService.ensureTrackingPermissions(context);
    if (!ok || !mounted) return;
    await _service.start();
  }

  Future<void> _stop() async {
    final w = await _service.stop();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(w == null
          ? 'Entrenamiento muy corto, no se guardó.'
          : '💾 Entrenamiento guardado: ${w.steps} pasos, '
          '${(w.distanceM / 1000).toStringAsFixed(2)} km'),
    ));
  }

  String _fmt(int s) =>
      '${(s ~/ 3600).toString().padLeft(2, '0')}:'
          '${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:'
          '${(s % 60).toString().padLeft(2, '0')}';

  void _followUser() {
    final c = _service.current;
    if (c == null || c == _lastCentered) return;
    _lastCentered = c;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _mapController.move(c, 17);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final topPadding =
        MediaQuery.of(context).padding.top + kToolbarHeight + 8;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text('Mi entrenamiento'),
        actions: [
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: 'Mi perfil',
            icon: const Icon(Icons.person),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Imagen de fondo a pantalla completa + capa oscura
          Image.asset('assets/images/fondo_dashboard.jpeg', fit: BoxFit.cover),
          const ColoredBox(color: Color(0x80000000)),
          ListenableBuilder(
            listenable: _service,
            builder: (context, _) {
              _followUser();
              final s = _service;
              final errors =
              [s.stepError, s.accelError, s.gyroError, s.gpsError]
                  .whereType<String>();
              return ListView(
                padding: EdgeInsets.fromLTRB(16, topPadding, 16, 16),
                children: [
                  // Tocar "Sin sesión activa" inicia el entrenamiento
                  _ActivityBanner(
                    activity: s.activity,
                    tracking: s.tracking,
                    onTap: s.tracking ? null : _start,
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.7,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: [
                      _Metric(Icons.timer, 'Tiempo', _fmt(s.seconds)),
                      _Metric(Icons.directions_walk, 'Pasos', '${s.steps}'),
                      _Metric(Icons.straighten, 'Distancia',
                          '${(s.distanceM / 1000).toStringAsFixed(2)} km'),
                      _Metric(Icons.speed, 'Velocidad',
                          '${s.speedKmh.toStringAsFixed(1)} km/h'),
                      _Metric(Icons.local_fire_department, 'Calorías',
                          '${s.calories.toStringAsFixed(0)} kcal'),
                      _Metric(Icons.height, 'Zancada',
                          '${s.strideLengthM.toStringAsFixed(2)} m'),
                    ],
                  ),
                  for (final e in errors)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        const Icon(Icons.warning_amber, color: Colors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(e,
                                style: const TextStyle(color: Colors.white))),
                      ]),
                    ),
                  const SizedBox(height: 12),
                  _Section(
                    title: 'Acelerómetro (m/s²)',
                    child: Column(children: [
                      Text('X: ${s.ax.toStringAsFixed(2)}   '
                          'Y: ${s.ay.toStringAsFixed(2)}   '
                          'Z: ${s.az.toStringAsFixed(2)}'),
                      const SizedBox(height: 4),
                      Text('Intensidad: ${s.intensity.toStringAsFixed(2)}'),
                      const SizedBox(height: 8),
                      _Sparkline(values: s.intensityHistory),
                    ]),
                  ),
                  _Section(
                    title: 'Giroscopio y orientación',
                    child: Column(children: [
                      Text(
                          'Velocidad angular (rad/s)\n'
                              'X: ${s.gx.toStringAsFixed(2)}   '
                              'Y: ${s.gy.toStringAsFixed(2)}   '
                              'Z: ${s.gz.toStringAsFixed(2)}',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(
                          'Inclinación → Pitch: ${s.pitch.toStringAsFixed(0)}°   '
                              'Roll: ${s.roll.toStringAsFixed(0)}°'),
                    ]),
                  ),
                  _Section(
                    title: 'Mapa en tiempo real',
                    child: SizedBox(
                      height: 280,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter:
                            s.current ?? const LatLng(20.1011, -98.7591),
                            initialZoom: 16,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.example.fitness_app',
                            ),
                            PolylineLayer(polylines: [
                              Polyline(
                                  points: List.of(s.route),
                                  strokeWidth: 5,
                                  color: Colors.blue),
                            ]),
                            if (s.current != null)
                              MarkerLayer(markers: [
                                Marker(
                                  point: s.current!,
                                  width: 36,
                                  height: 36,
                                  child: const Icon(Icons.my_location,
                                      color: Colors.red, size: 32),
                                ),
                              ]),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  s.tracking
                      ? FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: const EdgeInsets.all(16)),
                    onPressed: _stop,
                    icon: const Icon(Icons.stop),
                    label: const Text('Finalizar y guardar'),
                  )
                      : FilledButton.icon(
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(16)),
                    onPressed: _start,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Iniciar entrenamiento'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      padding: const EdgeInsets.all(16),
                    ),
                    onPressed: () =>
                        confirmAndExit(context, tracking: s.tracking),
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('Salir de la aplicación'),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ActivityBanner extends StatelessWidget {
  final String activity;
  final bool tracking;
  final VoidCallback? onTap;
  const _ActivityBanner({
    required this.activity,
    required this.tracking,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = activity == 'Trote'
        ? Icons.directions_run
        : activity == 'Caminata'
        ? Icons.directions_walk
        : Icons.accessibility_new;
    return Card(
      color: tracking ? cs.primaryContainer : _cardColor(context),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, size: 36),
        title: Text(tracking ? activity : 'Sin sesión activa',
            style: Theme.of(context).textTheme.titleLarge),
        subtitle: Text(tracking
            ? 'Estado detectado por acelerómetro'
            : 'Toca aquí para iniciar'),
        trailing: tracking
            ? null
            : Icon(Icons.play_circle_fill, size: 36, color: cs.primary),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Metric(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _cardColor(context),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _cardColor(context),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: Center(child: child)),
          ],
        ),
      ),
    );
  }
}

/// Mini gráfico de barras de intensidad de actividad.
class _Sparkline extends StatelessWidget {
  final List<double> values;
  const _Sparkline({required this.values});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 60,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in values)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                height: (v * 12).clamp(2.0, 60.0),
                color: color,
              ),
            ),
        ],
      ),
    );
  }
}