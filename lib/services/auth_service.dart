import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PasswordStrength { empty, notSecure, lowSecure, verySecure }

/// Reglas y nivel de seguridad de la contraseña (exactamente 8 caracteres).
class PasswordRules {
  static const int length = 8;
  static final RegExp _letter = RegExp(r'[A-Za-zÁÉÍÓÚÜáéíóúüÑñ]');
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _symbol = RegExp(r'[^A-Za-zÁÉÍÓÚÜáéíóúüÑñ0-9\s]');

  static PasswordStrength strength(String p) {
    if (p.isEmpty) return PasswordStrength.empty;
    if (p.length < length) return PasswordStrength.notSecure;
    final types = [_letter, _digit, _symbol].where((r) => r.hasMatch(p)).length;
    if (types >= 3) return PasswordStrength.verySecure;
    if (types == 2) return PasswordStrength.lowSecure;
    return PasswordStrength.notSecure;
  }

  static String label(PasswordStrength s) {
    switch (s) {
      case PasswordStrength.notSecure:
        return 'Contraseña no segura';
      case PasswordStrength.lowSecure:
        return 'Contraseña poco segura';
      case PasswordStrength.verySecure:
        return 'Contraseña muy segura';
      case PasswordStrength.empty:
        return '';
    }
  }

  static String? validate(String? v) {
    final p = v ?? '';
    if (p.isEmpty) return 'Ingresa tu contraseña';
    if (RegExp(r'\s').hasMatch(p)) return 'No se permiten espacios';
    if (p.length != length) return 'Debe tener exactamente 8 caracteres';
    return null;
  }
}

class Validators {
  static String? email(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Ingresa tu correo';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
      return 'Correo no válido';
    }
    return null;
  }

  static String normalizeName(String v) =>
      v.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String? fullName(String? v) {
    final t = normalizeName(v ?? '');
    if (t.isEmpty) return 'Ingresa tu nombre completo';
    final ok = RegExp(
        r'^[A-Za-zÁÉÍÓÚÜáéíóúüÑñ]+( [A-Za-zÁÉÍÓÚÜáéíóúüÑñ]+)+$')
        .hasMatch(t);
    if (!ok) return 'Escribe tu nombre y apellido (solo letras)';
    return null;
  }
}

/// Cuentas locales guardadas en el teléfono (contraseña con sal + SHA-256).
class AuthService {
  static const String _usersKey = 'users';
  static const String _lastKey = 'last_email';

  static String? currentEmail;
  static String? currentName;

  static Future<Map<String, dynamic>> _readUsers() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_usersKey);
    if (raw == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  static String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _newSalt() {
    final r = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// Devuelve null si todo salió bien, o el mensaje de error.
  static Future<String?> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final key = email.trim().toLowerCase();
    final users = await _readUsers();
    if (users.containsKey(key)) {
      return 'Este correo ya está registrado. Inicia sesión.';
    }
    final name = Validators.normalizeName(fullName);
    final salt = _newSalt();
    users[key] = {'name': name, 'salt': salt, 'hash': _hash(password, salt)};
    final p = await SharedPreferences.getInstance();
    await p.setString(_usersKey, jsonEncode(users));
    await p.setString(_lastKey, key);
    currentEmail = key;
    currentName = name;
    return null;
  }

  static Future<String?> login({
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final users = await _readUsers();
    final u = users[key];
    if (u == null) return 'No existe una cuenta con ese correo. Regístrate primero.';
    final map = Map<String, dynamic>.from(u as Map);
    if (_hash(password, map['salt'] as String) != map['hash']) {
      return 'Contraseña incorrecta.';
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_lastKey, key);
    currentEmail = key;
    currentName = map['name'] as String?;
    return null;
  }

  static Future<String?> lastEmail() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_lastKey);
  }

  /// Entra con la última cuenta usada (después de validar la huella).
  static Future<bool> loginWithLastUser() async {
    final last = await lastEmail();
    if (last == null) return false;
    final users = await _readUsers();
    final u = users[last];
    if (u == null) return false;
    currentEmail = last;
    currentName = Map<String, dynamic>.from(u as Map)['name'] as String?;
    return true;
  }

  static void logout() {
    currentEmail = null;
    currentName = null;
  }
}