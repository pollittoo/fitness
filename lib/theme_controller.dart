import 'package:flutter/material.dart';

/// Guarda el modo de tema de toda la app (claro, oscuro o según el sistema).
final ValueNotifier<ThemeMode> themeNotifier =
ValueNotifier<ThemeMode>(ThemeMode.system);