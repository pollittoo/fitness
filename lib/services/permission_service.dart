import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Permisos en tiempo de ejecución con diálogo explicativo previo (RNF-02).
class PermissionService {
  static Future<bool> ensureTrackingPermissions(BuildContext context) async {
    final loc = await Permission.locationWhenInUse.status;
    final act = await Permission.activityRecognition.status;
    if (loc.isGranted && act.isGranted) return true;

    if (!context.mounted) return false;
    final accept = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.security),
        title: const Text('Permisos necesarios'),
        content: const Text(
          '• Ubicación: para trazar tu recorrido en el mapa y calcular distancia y velocidad.\n\n'
              '• Actividad física: para contar tus pasos con el podómetro.\n\n'
              'Solo se usan durante tu entrenamiento.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar')),
        ],
      ),
    );
    if (accept != true) return false;

    final res = await [
      Permission.locationWhenInUse,
      Permission.activityRecognition,
    ].request();

    final locOk = res[Permission.locationWhenInUse]?.isGranted ?? false;
    if (!locOk) {
      if (context.mounted) await _settingsDialog(context);
      return false;
    }
    // Si se niega actividad física, la app sigue funcionando (sin podómetro).
    return true;
  }

  static Future<void> _settingsDialog(BuildContext context) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permiso de ubicación denegado'),
        content: const Text(
            'Sin ubicación no se puede trazar la ruta. Actívala desde los ajustes de la app.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          FilledButton(
            onPressed: () {
              openAppSettings();
              Navigator.pop(ctx);
            },
            child: const Text('Abrir ajustes'),
          ),
        ],
      ),
    );
  }
}