import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/workout.dart';
import '../services/auth_service.dart';
import '../services/db_service.dart';
import '../services/prefs_service.dart';
import '../widgets/app_actions.dart';
import '../widgets/app_style.dart';
import '../widgets/snow_widgets.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

const List<String> _phrases = [
  'Cada paso te acerca a tu mejor versión.',
  'Hoy es un gran día para moverte.',
  'La constancia vence al talento. ¡Tú puedes!',
  'Un entrenamiento más y estás más cerca de tu meta.',
  'Tu cuerpo puede, convence a tu mente.',
  'Pequeños pasos, grandes resultados.',
  'No tienes que ser perfecto, solo constante.',
];

List<DateTime> _lastSevenDays() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
}

String _n(int v) => v
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<DateTime> _days = _lastSevenDays();
  List<int> _weekSteps = List.filled(7, 0);
  int _sessions = 0;
  int _totalSteps = 0;
  int _todaySteps = 0;
  double _totalKm = 0;
  Workout? _last;

  // Meta diaria de pasos (editable)
  int _goal = PrefsService.defaultStepGoal;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _phrase {
    final d = DateTime.now();
    final dayOfYear = d.difference(DateTime(d.year, 1, 1)).inDays;
    return _phrases[dayOfYear % _phrases.length];
  }

  Future<void> _load() async {
    List<Workout> list = [];
    try {
      list = await DbService.instance.getAll();
    } catch (_) {}
    int goal = PrefsService.defaultStepGoal;
    try {
      goal = await PrefsService.loadStepGoal();
    } catch (_) {}
    final days = _lastSevenDays();
    final week = List<int>.filled(7, 0);
    for (final w in list) {
      final d = DateTime(w.date.year, w.date.month, w.date.day);
      final idx = (d.difference(days.first).inHours / 24).round();
      if (idx >= 0 && idx < 7) week[idx] += w.steps;
    }
    if (!mounted) return;
    setState(() {
      _goal = goal;
      _days = days;
      _weekSteps = week;
      _sessions = list.length;
      _totalSteps = list.fold<int>(0, (a, w) => a + w.steps);
      _totalKm = list.fold<double>(0, (a, w) => a + w.distanceM) / 1000;
      _todaySteps = week[6];
      _last = list.isEmpty ? null : list.first;
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _load(); // refresca el avance al volver
  }

  Future<void> _editGoal() async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(current: _goal),
    );
    if (value == null || !mounted) return;
    try {
      await PrefsService.saveStepGoal(value);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _goal = value);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✅ Meta actualizada: ${_n(value)} pasos al día')),
    );
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: '¿Cerrar sesión?',
      message: 'Volverás a la pantalla de inicio de sesión.',
      confirmLabel: 'Cerrar sesión',
      icon: Icons.logout,
    );
    if (!ok || !mounted) return;
    AuthService.logout();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + kToolbarHeight;
    final name = AuthService.currentName?.split(' ').first;
    final progress = (_todaySteps / _goal).clamp(0.0, 1.0);
    final remaining = (_goal - _todaySteps).clamp(0, _goal);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          IconButton(
            tooltip: 'Mi perfil',
            icon: const Icon(Icons.person),
            onPressed: () => _open(const ProfileScreen()),
          ),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings),
            onPressed: () => _open(const SettingsScreen()),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo de noche navideña
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0B1B3A), Color(0xFF16345F), Color(0xFF24508A)],
              ),
            ),
          ),
          ListView(
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 120),
            children: [
              // Título + mensaje de ánimo
              const Text('🎄 Fitness ❄️',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: Column(
                  children: [
                    Text(name == null ? '¡Ánimo!' : '¡Ánimo, $name!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(_phrase,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 16)),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Botón iniciar entrenamiento
              SnowCapped(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: kRed,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => _open(const DashboardScreen()),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Iniciar entrenamiento',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Tu avance
              SnowCapped(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tu avance',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _Stat(Icons.fitness_center, '$_sessions', 'Sesiones'),
                          _Stat(Icons.directions_walk, _n(_totalSteps), 'Pasos'),
                          _Stat(Icons.route, _totalKm.toStringAsFixed(1), 'Km'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _last == null
                            ? 'Aún no tienes entrenamientos guardados. ¡Hoy es un gran día para empezar!'
                            : 'Último entrenamiento: '
                            '${DateFormat('dd/MM/yyyy HH:mm').format(_last!.date)}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Meta de hoy (editable)
              SnowCapped(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Meta de hoy',
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold)),
                          ),
                          IconButton(
                            tooltip: 'Editar meta',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.edit, size: 22),
                            onPressed: _editGoal,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 12,
                          color: kRed,
                          backgroundColor: Colors.black12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_n(_todaySteps)} / ${_n(_goal)} pasos',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(progress >= 1
                          ? '🎉 ¡Meta cumplida! Gran trabajo.'
                          : 'Te faltan ${_n(remaining)} pasos. ¡Tú puedes!'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Últimos 7 días
              SnowCapped(
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Últimos 7 días (pasos)',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      _WeekBars(values: _weekSteps, days: _days),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Nieve acumulada abajo y nieve cayendo
          const Positioned(left: 0, right: 0, bottom: 0, child: SnowDrift()),
          const SnowfallOverlay(),
        ],
      ),
    );
  }
}

/// Diálogo para escribir la meta diaria de pasos.
class _GoalDialog extends StatefulWidget {
  final int current;
  const _GoalDialog({required this.current});

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl =
  TextEditingController(text: '${widget.current}');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String? _validate(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null || n < 1) return 'Escribe un número válido';
    if (n > 100000) return 'Máximo 100,000 pasos';
    return null;
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.pop(context, int.parse(_ctrl.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.flag),
      title: const Text('Editar meta diaria'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(
            labelText: 'Pasos al día',
            suffixText: 'pasos',
            border: OutlineInputBorder(),
          ),
          validator: _validate,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: _submit,
            child: const Text('Guardar')),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Stat(this.icon, this.value, this.label);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: kBlue, size: 26),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _WeekBars extends StatelessWidget {
  final List<int> values;
  final List<DateTime> days;
  const _WeekBars({required this.values, required this.days});

  static const List<String> _labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  String _short(int v) =>
      v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : '$v';

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<int>(1, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 130,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(values[i] == 0 ? '' : _short(values[i]),
                      style: const TextStyle(fontSize: 10)),
                  const SizedBox(height: 2),
                  Container(
                    height: 4 + (values[i] / maxV) * 80,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i == 6 ? kRed : kBlue,
                      borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_labels[days[i].weekday - 1],
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                          i == 6 ? FontWeight.bold : FontWeight.normal)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}