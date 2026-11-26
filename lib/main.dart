import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'services/prefs_service.dart';
import 'theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    themeNotifier.value = await PrefsService.loadTheme();
  } catch (_) {}
  runApp(const FitnessApp());
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key});

  static const Color _seed = Color(0xFF6D1B34);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Fitness',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: _seed,
            brightness: Brightness.light,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: _seed,
            brightness: Brightness.dark,
          ),
          themeMode: mode,
          home: const LoginScreen(),
        );
      },
    );
  }
}