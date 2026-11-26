import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/db_service.dart';
import '../services/prefs_service.dart';
import '../theme_controller.dart';
import '../widgets/app_actions.dart';
import '../widgets/app_style.dart';

/// Ajustes: modo oscuro, seguridad, permisos, restablecer datos y salir.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  final LocalAuthentication _auth = LocalAuthentication();

  PermissionStatus? _loc;
  PermissionStatus? _act;
  bool _hasFingerprint = false;
  bool _hasPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Al volver desde los ajustes del sistema se actualiza el estado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final loc = await Permission.locationWhenInUse.status;
    final act = await Permission.activityRecognition.status;
    bool finger = false;
    bool pin = false;
    try {
      pin = await _auth.isDeviceSupported();
      finger = (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _loc = loc;
      _act = act;
      _hasFingerprint = finger;
      _hasPin = pin;
    });
  }

  String _permText(PermissionStatus? s) {
    if (s == null) return 'Verificando...';
    if (s.isGranted) return 'Concedido';
    if (s.isPermanentlyDenied) return 'Bloqueado: actívalo en ajustes';
    return 'No concedido';
  }

  Future<void> _ask(Permission p, PermissionStatus? current, String title,
      String reason) async {
    if (current?.isGranted ?? false) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Este permiso ya está concedido')));
      return;
    }
    if (await p.isPermanentlyDenied) {
      await openAppSettings();
      return;
    }
    if (!mounted) return;
    final ok = await confirmDialog(
      context,
      title: title,
      message: reason,
      confirmLabel: 'Continuar',
      icon: Icons.security,
    );
    if (!ok) return;
    await p.request();
    await _load();
  }

  Future<void> _testFingerprint() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Verifica tu huella para comprobar el acceso',
        options:
        const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
          Text(ok ? '✅ Huella verificada' : '❌ Huella no reconocida')));
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error biométrico: ${e.message ?? e.code}')));
    }
  }

  /// Borra el perfil (campos vacíos) y todo el historial de entrenamientos.
  Future<void> _resetAll() async {
    final ok = await confirmDialog(
      context,
      title: '¿Restablecer todos los datos?',
      message: 'Se borrarán tu perfil (edad, peso y estatura) y todo el '
          'historial de entrenamientos. Esta acción no se puede deshacer.',
      confirmLabel: 'Restablecer',
      icon: Icons.warning_amber,
    );
    if (!ok) return;
    try {
      await PrefsService.clearProfile();
      await DbService.instance.deleteAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Datos restablecidos')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudieron restablecer los datos')));
    }
  }

  Widget _divider(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: isDark(context) ? Colors.white70 : kBlue,
  );

  Widget _permTile({
    required IconData icon,
    required String title,
    required PermissionStatus? status,
    required VoidCallback onPressed,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Icon(icon, size: 28),
      title: Text(title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      subtitle: Text(_permText(status)),
      trailing: TextButton(
        onPressed: onPressed,
        child: const Text('Solicitar',
            style: TextStyle(color: kRed, fontWeight: FontWeight.bold)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: screenBg(context),
      appBar: AppBar(
        title: const Text('Ajustes'),
        backgroundColor: screenBg(context),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Modo oscuro
          AppCard(
            padding: EdgeInsets.zero,
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeNotifier,
              builder: (ctx, mode, _) => SwitchListTile(
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                title: const Text('Modo oscuro',
                    style:
                    TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                subtitle: const Text('Cambia la apariencia de la aplicación'),
                value: isDark(ctx),
                activeColor: Colors.white,
                activeTrackColor: kRed,
                onChanged: (v) {
                  final m = v ? ThemeMode.dark : ThemeMode.light;
                  themeNotifier.value = m;
                  PrefsService.saveTheme(m);
                },
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Seguridad y permisos
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.security, size: 28),
                  title: const Text('Seguridad de acceso',
                      style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      'Huella: ${_hasFingerprint ? 'Disponible' : 'No disponible'}'
                          ' - PIN: ${_hasPin ? 'Configurado' : 'No configurado'}'),
                  onTap: _hasFingerprint ? _testFingerprint : null,
                ),
                _divider(context),
                _permTile(
                  icon: Icons.location_on_outlined,
                  title: 'Permiso de ubicación (GPS)',
                  status: _loc,
                  onPressed: () => _ask(
                    Permission.locationWhenInUse,
                    _loc,
                    'Permiso de ubicación',
                    'Usaremos tu ubicación para trazar el recorrido en el mapa y calcular distancia y velocidad durante tu entrenamiento.',
                  ),
                ),
                _divider(context),
                _permTile(
                  icon: Icons.directions_walk,
                  title: 'Permiso de actividad física',
                  status: _act,
                  onPressed: () => _ask(
                    Permission.activityRecognition,
                    _act,
                    'Permiso de actividad física',
                    'Usaremos el sensor de pasos de tu teléfono para contar tus pasos durante el entrenamiento.',
                  ),
                ),
                _divider(context),
                ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.settings_applications, size: 28),
                  title: const Text('Ajustes del sistema Android',
                      style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Administrar permisos manualmente si fueron bloqueados'),
                  onTap: openAppSettings,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Datos y salida
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading:
                  const Icon(Icons.restart_alt, size: 28, color: kRed),
                  title: const Text('Restablecer datos',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: kRed)),
                  subtitle: const Text(
                      'Borra tu perfil y el historial de entrenamientos'),
                  onTap: _resetAll,
                ),
                _divider(context),
                ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: const Icon(Icons.exit_to_app, size: 28),
                  title: const Text('Salir de la aplicación',
                      style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: const Text('Cierra la aplicación'),
                  onTap: () => confirmAndExit(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}