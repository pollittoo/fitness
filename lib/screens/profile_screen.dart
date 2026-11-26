import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/prefs_service.dart';
import '../widgets/app_actions.dart';
import '../widgets/app_style.dart';

/// Mi Perfil: edad, peso y estatura editables + cálculo automático.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  int? _age;
  int? _weight;
  int? _height;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await PrefsService.loadProfile();
      _age = p.age;
      _weight = p.weightKg;
      _height = p.heightCm;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  UserProfile get _profile =>
      UserProfile(age: _age, weightKg: _weight, heightCm: _height);

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (!_profile.isComplete) {
      _snack('Completa edad, peso y estatura para guardar');
      return;
    }
    await PrefsService.saveProfile(_profile);
    if (!mounted) return;
    _snack('✅ Perfil guardado');
  }

  Future<void> _reset() async {
    final ok = await confirmDialog(
      context,
      title: '¿Restablecer datos?',
      message: 'Se borrarán tu edad, peso y estatura. Los campos quedarán vacíos.',
      confirmLabel: 'Restablecer',
      icon: Icons.restart_alt,
    );
    if (!ok || !mounted) return;
    await PrefsService.clearProfile();
    if (!mounted) return;
    setState(() {
      _age = null;
      _weight = null;
      _height = null;
    });
    _snack('Datos restablecidos');
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final stride = p.strideLengthM;
    final bmi = p.bmi;
    return Scaffold(
      backgroundColor: screenBg(context),
      appBar: AppBar(
        title: const Text('Mi Perfil'),
        backgroundColor: screenBg(context),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              children: [
                _NumberDropdown(
                  label: 'Edad (años)',
                  value: _age,
                  min: 10,
                  max: 100,
                  suffix: 'años',
                  onChanged: (v) => setState(() => _age = v),
                ),
                const SizedBox(height: 14),
                _NumberDropdown(
                  label: 'Peso (kg)',
                  value: _weight,
                  min: 30,
                  max: 200,
                  suffix: 'kg',
                  onChanged: (v) => setState(() => _weight = v),
                ),
                const SizedBox(height: 14),
                _NumberDropdown(
                  label: 'Estatura (cm)',
                  value: _height,
                  min: 120,
                  max: 220,
                  suffix: 'cm',
                  onChanged: (v) => setState(() => _height = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Cálculo automático del sistema',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Text(
                      'Longitud de zancada estimada: '
                          '${stride == null ? '—' : '${stride.toStringAsFixed(2)} m'}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text(
                      'IMC estimado: '
                          '${bmi == null ? '—' : '${bmi.toStringAsFixed(1)} (${p.bmiCategory})'}',
                      style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _save,
            child: const Text('Guardar cambios',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: kRed,
              side: const BorderSide(color: kRed, width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _reset,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Restablecer datos',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _NumberDropdown extends StatelessWidget {
  final String label;
  final int? value;
  final int min;
  final int max;
  final String suffix;
  final ValueChanged<int> onChanged;

  const _NumberDropdown({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.suffix,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: kBlue),
    );
    return DropdownButtonFormField<int>(
      // La key fuerza a reconstruir el campo cuando el valor cambia o se vacía.
      key: ValueKey('$label-$value'),
      value: value,
      isExpanded: true,
      menuMaxHeight: 320,
      hint: const Text('Selecciona'),
      decoration: InputDecoration(
        labelText: label,
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      items: [
        for (var i = min; i <= max; i++)
          DropdownMenuItem(value: i, child: Text('$i $suffix')),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}