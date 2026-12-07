import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/home_screen.dart';
import '../../core/storage_service.dart';
import '../../core/widgets/ui_helpers.dart';
import 'register_screen.dart';
import 'change_password_screen.dart';
import 'recover_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoCtrl = TextEditingController();
  final _claveCtrl = TextEditingController();
  bool _cargando = false;
  bool _verClave = false;

  @override
  void dispose() {
    _correoCtrl.dispose();
    _claveCtrl.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      final data = await ApiClient.post('/auth/login', {
        'correo': _correoCtrl.text.trim(),
        'clave': _claveCtrl.text,
      });
      await StorageService.guardarToken(data['token'] as String);
      if (!mounted) return;
      final obligatorio = await StorageService.cambioObligatorio();
      if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
       builder: (_) => obligatorio
        ? const ChangePasswordScreen(obligatorio: true)
        : const HomeScreen(),
        ),
        (_) => false,
      );
    } catch (e) {
      if (mounted) {
        mostrarError(
          context,
          e is ApiException ? e : 'No se pudo conectar. Revisa tu internet.',
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.receipt_long, size: 72),
                  const SizedBox(height: 12),
                  Text(
                    'Facturación electrónica',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _correoCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo',
                      prefixIcon: Icon(Icons.email),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Escribe tu correo';
                      if (!t.contains('@')) return 'Correo no válido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _claveCtrl,
                    obscureText: !_verClave,
                    decoration: InputDecoration(
                      labelText: 'Clave',
                      prefixIcon: const Icon(Icons.lock),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_verClave
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () =>
                            setState(() => _verClave = !_verClave),
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Escribe tu clave' : null,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _cargando ? null : _entrar,
                    child: _cargando
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Entrar'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _cargando
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RecoverScreen(),
                            ),
                          ),
                    child: const Text('¿Olvidaste tu clave?'),
                  ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _cargando
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RegisterScreen()),
                      ),
              child: const Text('¿No tienes cuenta? Regístrate'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}