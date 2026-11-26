import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

/// Persistencia local de perfil, tema y meta diaria de pasos.
class PrefsService {
  static const int defaultStepGoal = 6000;

  static Future<UserProfile> loadProfile() async {
    final p = await SharedPreferences.getInstance();
    return UserProfile(
      age: p.getInt('age'),
      weightKg: p.getInt('weight'),
      heightCm: p.getInt('height'),
    );
  }

  static Future<void> saveProfile(UserProfile profile) async {
    final p = await SharedPreferences.getInstance();
    Future<void> put(String key, int? v) async =>
        v == null ? await p.remove(key) : await p.setInt(key, v);
    await put('age', profile.age);
    await put('weight', profile.weightKg);
    await put('height', profile.heightCm);
  }

  /// Deja el perfil vacío.
  static Future<void> clearProfile() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('age');
    await p.remove('weight');
    await p.remove('height');
  }

  static Future<ThemeMode> loadTheme() async {
    final p = await SharedPreferences.getInstance();
    switch (p.getString('theme')) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  static Future<void> saveTheme(ThemeMode mode) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme', mode.name);
  }

  /// Meta diaria de pasos.
  static Future<int> loadStepGoal() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('step_goal') ?? defaultStepGoal;
  }

  static Future<void> saveStepGoal(int steps) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('step_goal', steps);
  }
}