import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:pedometer/pedometer.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../models/workout.dart';
import 'db_service.dart';
import 'prefs_service.dart';

/// Gestiona podómetro, acelerómetro, giroscopio y GPS.
/// Todos los streams se cancelan en [dispose]/[stop] y se pausan en segundo plano.
class TrackingService extends ChangeNotifier {
  bool tracking = false;
  DateTime? _startedAt;
  int seconds = 0;

  // Datos del perfil (se cargan al iniciar cada sesión)
  double strideLengthM = 0.70;
  double weightKg = 71;
  double calories = 0;

  // Podómetro
  int steps = 0;
  int? _baseSteps;

  // Acelerómetro
  double ax = 0, ay = 0, az = 0;
  double intensity = 0;
  String activity = 'Reposo';
  final List<double> intensityHistory = [];

  // Giroscopio / orientación
  double gx = 0, gy = 0, gz = 0;
  double pitch = 0, roll = 0;

  // GPS
  final List<LatLng> route = [];
  LatLng? current;
  double gpsDistanceM = 0;
  double speedKmh = 0;

  // Errores / fallbacks (RNF-04)
  String? stepError, accelError, gyroError, gpsError;

  StreamSubscription<StepCount>? _stepSub;
  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<Position>? _gpsSub;
  Timer? _timer;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;

  /// Distancia por GPS; si no hay GPS, se estima con pasos × zancada del perfil.
  double get distanceM =>
      gpsDistanceM > 0 ? gpsDistanceM : steps * strideLengthM;

  void _notify({bool force = false}) {
    if (_disposed) return;
    final now = DateTime.now();
    if (force || now.difference(_lastNotify).inMilliseconds >= 200) {
      _lastNotify = now;
      notifyListeners();
    }
  }

  Future<void> start() async {
    if (tracking) return;
    seconds = 0;
    steps = 0;
    _baseSteps = null;
    gpsDistanceM = 0;
    speedKmh = 0;
    calories = 0;
    route.clear();
    intensityHistory.clear();
    stepError = accelError = gyroError = gpsError = null;
    tracking = true;
    _startedAt = DateTime.now();

    // Carga el perfil del usuario (zancada y peso)
    try {
      final profile = await PrefsService.loadProfile();
      strideLengthM = profile.strideLengthM ?? 0.70;
      weightKg = profile.weightKg?.toDouble() ?? 70;
    } catch (_) {}

    _startTimer();
    _listenSteps();
    _listenAccel();
    _listenGyro();
    _notify(force: true);
    await _listenGps();
    _notify(force: true);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds = DateTime.now().difference(_startedAt!).inSeconds;
      intensityHistory.add(intensity);
      if (intensityHistory.length > 40) intensityHistory.removeAt(0);
      // Calorías = MET × peso(kg) × horas
      final met = activity == 'Trote'
          ? 7.0
          : activity == 'Caminata'
          ? 3.5
          : 1.0;
      calories += met * weightKg / 3600;
      _notify(force: true);
    });
  }

  void _listenSteps() {
    try {
      _stepSub = Pedometer.stepCountStream.listen(
            (e) {
          _baseSteps ??= e.steps;
          steps = e.steps - _baseSteps!;
          _notify();
        },
        onError: (_) {
          stepError = 'Podómetro no disponible en este dispositivo';
          _notify(force: true);
        },
      );
    } catch (_) {
      stepError = 'Podómetro no disponible en este dispositivo';
    }
  }

  void _listenAccel() {
    try {
      _accSub = accelerometerEventStream(
          samplingPeriod: SensorInterval.uiInterval)
          .listen(
            (e) {
          ax = e.x;
          ay = e.y;
          az = e.z;
          final mag = sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
          final delta = (mag - 9.81).abs();
          intensity = intensity * 0.85 + delta * 0.15; // filtro suavizado
          activity = intensity < 0.5
              ? 'Reposo'
              : intensity < 3.0
              ? 'Caminata'
              : 'Trote';
          // Inclinación a partir de la gravedad
          pitch = atan2(-e.x, sqrt(e.y * e.y + e.z * e.z)) * 180 / pi;
          roll = atan2(e.y, e.z) * 180 / pi;
          _notify();
        },
        onError: (_) {
          accelError = 'Acelerómetro no disponible';
          _notify(force: true);
        },
      );
    } catch (_) {
      accelError = 'Acelerómetro no disponible';
    }
  }

  void _listenGyro() {
    try {
      _gyroSub = gyroscopeEventStream(samplingPeriod: SensorInterval.uiInterval)
          .listen(
            (e) {
          gx = e.x;
          gy = e.y;
          gz = e.z;
          _notify();
        },
        onError: (_) {
          gyroError = 'Giroscopio no disponible';
          _notify(force: true);
        },
      );
    } catch (_) {
      gyroError = 'Giroscopio no disponible';
    }
  }

  Future<void> _listenGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        gpsError = 'El GPS está desactivado. Actívalo para trazar la ruta.';
        return;
      }
      try {
        final p = await Geolocator.getCurrentPosition();
        if (_disposed || !tracking) return;
        _addPoint(p);
      } catch (_) {}
      if (_disposed || !tracking) return;
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 5,
        ),
      ).listen(
        _addPoint,
        onError: (_) {
          gpsError = 'Error al obtener la ubicación';
          _notify(force: true);
        },
      );
    } catch (_) {
      gpsError = 'GPS no disponible';
    }
  }

  void _addPoint(Position p) {
    final pt = LatLng(p.latitude, p.longitude);
    if (route.isNotEmpty) {
      final last = route.last;
      final d = Geolocator.distanceBetween(
          last.latitude, last.longitude, pt.latitude, pt.longitude);
      if (d < 2 || p.accuracy > 40) return; // descarta ruido
      gpsDistanceM += d;
    }
    route.add(pt);
    current = pt;
    speedKmh = max(0, p.speed) * 3.6;
    _notify(force: true);
  }

  // ---- Optimización de batería (RNF-01) ----
  void pauseListeners() {
    _stepSub?.pause();
    _accSub?.pause();
    _gyroSub?.pause();
    _gpsSub?.pause();
    _timer?.cancel();
  }

  void resumeListeners() {
    if (!tracking) return;
    _stepSub?.resume();
    _accSub?.resume();
    _gyroSub?.resume();
    _gpsSub?.resume();
    _startTimer();
  }

  void _cancelAll() {
    _stepSub?.cancel();
    _accSub?.cancel();
    _gyroSub?.cancel();
    _gpsSub?.cancel();
    _timer?.cancel();
    _stepSub = _accSub = _gyroSub = _gpsSub = null;
    _timer = null;
  }

  /// Detiene el entrenamiento y lo guarda en SQLite. Devuelve null si fue muy corto.
  Future<Workout?> stop() async {
    if (!tracking) return null;
    seconds = DateTime.now().difference(_startedAt!).inSeconds;
    _cancelAll();
    tracking = false;
    activity = 'Reposo';
    intensity = 0;

    Workout? saved;
    if (seconds >= 3) {
      saved = Workout(
        date: _startedAt!,
        durationSec: seconds,
        steps: steps,
        distanceM: distanceM,
        route: List.of(route),
      );
      await DbService.instance.insert(saved);
    }
    _notify(force: true);
    return saved;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelAll();
    super.dispose();
  }
}