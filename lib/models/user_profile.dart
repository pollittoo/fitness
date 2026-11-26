/// Datos del usuario (pueden estar vacíos) y cálculos automáticos del sistema.
class UserProfile {
  final int? age;
  final int? weightKg;
  final int? heightCm;

  const UserProfile({this.age, this.weightKg, this.heightCm});

  bool get isComplete => age != null && weightKg != null && heightCm != null;

  /// Longitud de zancada estimada en metros (estatura × 0.415).
  double? get strideLengthM =>
      heightCm == null ? null : heightCm! * 0.415 / 100;

  /// Índice de masa corporal.
  double? get bmi {
    if (heightCm == null || weightKg == null) return null;
    final m = heightCm! / 100;
    return weightKg! / (m * m);
  }

  String get bmiCategory {
    final b = bmi;
    if (b == null) return '';
    if (b < 18.5) return 'Bajo peso';
    if (b < 25) return 'Peso normal';
    if (b < 30) return 'Sobrepeso';
    return 'Obesidad';
  }
}