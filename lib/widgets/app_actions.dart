import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_style.dart';

/// Diálogo de confirmación reutilizable. Devuelve true si el usuario acepta.
Future<bool> confirmDialog(
    BuildContext context, {
      required String title,
      required String message,
      String confirmLabel = 'Aceptar',
      IconData icon = Icons.help_outline,
    }) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(icon),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return result == true;
}

/// Pregunta si quiere salir y, si acepta, cierra la aplicación.
Future<void> confirmAndExit(BuildContext context,
    {bool tracking = false}) async {
  final ok = await confirmDialog(
    context,
    title: '¿Salir de la aplicación?',
    message: tracking
        ? 'Tienes un entrenamiento en curso. Si sales ahora, no se guardará.'
        : '¿Estás seguro de que quieres salir?',
    confirmLabel: 'Salir',
    icon: Icons.exit_to_app,
  );
  if (ok) await SystemNavigator.pop();
}