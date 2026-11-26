import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../services/auth_service.dart';
import '../widgets/app_style.dart';
import 'home_screen.dart';

/// Inicio de sesión / registro con correo y contraseña
/// (+ huella y rostro como acceso rápido).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final LocalAuthentication _auth = LocalAuthentication();

  bool _isRegister = false;
  bool _obscure = true;
  bool _busy = false;
  bool _explained = false;
  bool _explainedFace = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _prefillEmail();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _prefillEmail() async {
    try {
      final last = await AuthService.lastEmail();
      if (last != null && mounted && _emailCtrl.text.isEmpty) {
        setState(() => _emailCtrl.text = last);
      }
    } catch (_) {}
  }

  void _setMode(bool register) {
    if (_isRegister == register) return;
    final email = _emailCtrl.text;
    _formKey.currentState?.reset();
    _emailCtrl.text = email;
    _passCtrl.clear();
    _nameCtrl.clear();
    setState(() {
      _isRegister = register;
      _message = null;
    });
  }

  void _goHome() {
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? error;
    try {
      error = _isRegister
          ? await AuthService.register(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        fullName: _nameCtrl.text,
      )
          : await AuthService.login(
        email: _emailCtrl.text,
        password: _passCtrl.text,
      );
    } catch (_) {
      error = 'Ocurrió un error inesperado. Intenta de nuevo.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error;
    });
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isRegister
            ? '✅ Cuenta creada correctamente'
            : '✅ Inicio de sesión exitoso'),
      ));
      _goHome();
    }
  }

  // ---------- Huella (acceso rápido) ----------
  Future<bool> _explain() async {
    if (_explained) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.fingerprint),
        title: const Text('Autenticación biométrica'),
        content: const Text(
            'Usaremos la huella registrada en tu dispositivo para proteger tu perfil. '
                'Tu huella nunca sale del teléfono ni es almacenada por la app.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar')),
        ],
      ),
    );
    _explained = ok == true;
    return _explained;
  }

  Future<void> _loginWithFingerprint() async {
    String? last;
    try {
      last = await AuthService.lastEmail();
    } catch (_) {}
    if (!mounted) return;
    if (last == null) {
      setState(() => _message =
      'Primero regístrate o inicia sesión con tu contraseña. '
          'Después podrás entrar con tu huella.');
      return;
    }
    if (!await _explain() || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final supported = await _auth.isDeviceSupported();
      final canBio = await _auth.canCheckBiometrics;
      if (!supported || !canBio) {
        _message =
        'Este dispositivo no tiene sensor de huella o no hay huellas registradas. '
            'Regístrala en Ajustes > Seguridad.';
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: 'Coloca tu huella para acceder a tu perfil',
        options:
        const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!mounted) return;
      if (ok) {
        final logged = await AuthService.loginWithLastUser();
        if (!mounted) return;
        if (logged) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Autenticación exitosa')),
          );
          _goHome();
        } else {
          _message = 'No se encontró la cuenta. Inicia sesión con tu contraseña.';
        }
      } else {
        _message = '❌ Huella no reconocida. Intenta de nuevo.';
      }
    } on PlatformException catch (e) {
      _message = 'Error biométrico: ${e.message ?? e.code}';
    } catch (_) {
      _message = 'Ocurrió un error inesperado al autenticar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- Rostro (acceso rápido) ----------
  Future<bool> _explainFace() async {
    if (_explainedFace) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.face),
        title: const Text('Reconocimiento facial'),
        content: const Text(
            'Usaremos el reconocimiento facial registrado en tu dispositivo para proteger tu perfil. '
                'Tu rostro nunca sale del teléfono ni es almacenado por la app.\n\n'
                'Si tu teléfono no tiene un rostro registrado, Android usará el '
                'método biométrico que tengas configurado.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar')),
        ],
      ),
    );
    _explainedFace = ok == true;
    return _explainedFace;
  }

  Future<void> _loginWithFace() async {
    String? last;
    try {
      last = await AuthService.lastEmail();
    } catch (_) {}
    if (!mounted) return;
    if (last == null) {
      setState(() => _message =
      'Primero regístrate o inicia sesión con tu contraseña. '
          'Después podrás entrar con tu rostro.');
      return;
    }
    if (!await _explainFace() || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final supported = await _auth.isDeviceSupported();
      final available = await _auth.getAvailableBiometrics();
      if (!supported || available.isEmpty) {
        _message =
        'Este dispositivo no tiene reconocimiento facial o no hay un rostro registrado. '
            'Regístralo en Ajustes > Seguridad.';
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: 'Mira la cámara frontal para acceder a tu perfil',
        options:
        const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!mounted) return;
      if (ok) {
        final logged = await AuthService.loginWithLastUser();
        if (!mounted) return;
        if (logged) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Rostro reconocido')),
          );
          _goHome();
        } else {
          _message = 'No se encontró la cuenta. Inicia sesión con tu contraseña.';
        }
      } else {
        _message = '❌ Rostro no reconocido. Intenta de nuevo.';
      }
    } on PlatformException catch (e) {
      _message = 'Error biométrico: ${e.message ?? e.code}';
    } catch (_) {
      _message = 'Ocurrió un error inesperado al autenticar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _dec(String label, IconData icon,
      {String? helper, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      helperText: helper,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/fondo_dashboard.jpeg', fit: BoxFit.cover),
          const ColoredBox(color: Color(0x99000000)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      
                      const SizedBox(height: 8),
                      const Text('Fitness',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          _isRegister
                              ? 'Crea tu cuenta para comenzar'
                              : 'Inicia sesión para continuar',
                          style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 20),
                      Card(
                        color: dark
                            ? const Color(0xE61E1E1E)
                            : const Color(0xE6FFFFFF),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: SegmentedButton<bool>(
                                    showSelectedIcon: false,
                                    segments: const [
                                      ButtonSegment(
                                          value: false,
                                          label: Text('Iniciar sesión')),
                                      ButtonSegment(
                                          value: true,
                                          label: Text('Registrarse')),
                                    ],
                                    selected: {_isRegister},
                                    onSelectionChanged: (s) =>
                                        _setMode(s.first),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (_isRegister) ...[
                                  TextFormField(
                                    controller: _nameCtrl,
                                    textCapitalization:
                                    TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    decoration: _dec('Nombre completo',
                                        Icons.person_outline),
                                    validator: Validators.fullName,
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  decoration:
                                  _dec('Correo', Icons.email_outlined),
                                  validator: Validators.email,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passCtrl,
                                  obscureText: _obscure,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  inputFormatters: [
                                    LengthLimitingTextInputFormatter(
                                        PasswordRules.length),
                                    FilteringTextInputFormatter.deny(
                                        RegExp(r'\s')),
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: _dec(
                                    'Contraseña',
                                    Icons.lock_outline,
                                    helper: _isRegister
                                        ? '8 caracteres: letras, números y símbolos'
                                        : null,
                                    suffix: IconButton(
                                      icon: Icon(_obscure
                                          ? Icons.visibility
                                          : Icons.visibility_off),
                                      onPressed: () => setState(
                                              () => _obscure = !_obscure),
                                    ),
                                  ),
                                  validator: PasswordRules.validate,
                                ),
                                if (_isRegister) ...[
                                  const SizedBox(height: 10),
                                  _StrengthIndicator(password: _passCtrl.text),
                                ],
                                const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: kRed,
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(14)),
                                    ),
                                    onPressed: _busy ? null : _submit,
                                    child: _busy
                                        ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white),
                                    )
                                        : Text(
                                        _isRegister
                                            ? 'Crear cuenta'
                                            : 'Iniciar sesión',
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_message != null) ...[
                        const SizedBox(height: 14),
                        Text(_message!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 20),
                        ),
                        onPressed: _busy ? null : _loginWithFingerprint,
                        icon: const Icon(Icons.fingerprint, size: 26),
                        label: const Text('Entrar con huella'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 20),
                        ),
                        onPressed: _busy ? null : _loginWithFace,
                        icon: const Icon(Icons.face, size: 26),
                        label: const Text('Entrar con rostro'),
                      ),
                      // Solo para pruebas en emulador (se oculta en release).
                      if (kDebugMode)
                        TextButton(
                          onPressed: _goHome,
                          child: const Text('Entrar sin cuenta (solo debug)',
                              style: TextStyle(color: Colors.white70)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de 3 niveles: no segura / poco segura / muy segura.
class _StrengthIndicator extends StatelessWidget {
  final String password;
  const _StrengthIndicator({required this.password});

  @override
  Widget build(BuildContext context) {
    final s = PasswordRules.strength(password);
    if (s == PasswordStrength.empty) return const SizedBox.shrink();

    final Color color;
    final int filled;
    switch (s) {
      case PasswordStrength.verySecure:
        color = Colors.green;
        filled = 3;
        break;
      case PasswordStrength.lowSecure:
        color = Colors.orange;
        filled = 2;
        break;
      default:
        color = Colors.red;
        filled = 1;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: 6,
                    margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: i < filled ? color : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(PasswordRules.label(s),
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          Text('${password.length}/${PasswordRules.length} caracteres',
              style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}