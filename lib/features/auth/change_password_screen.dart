import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/home_screen.dart';
import '../../core/storage_service.dart';
import '../../core/widgets/ui_helpers.dart';

class ChangePasswordScreen extends StatefulWidget {
  final bool obligatorio;
  const ChangePasswordScreen({super.key, this.obligatorio = false});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _actualCtrl = TextEditingController();
  final _nuevaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();
  bool _cargando = false;

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  Future<void> _cambiar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      await ApiClient.post('/auth/cambiar-clave', {
        'actual': _actualCtrl.text,
        'nueva': _nuevaCtrl.text,
      });
      await StorageService.limpiarCambioObligatorio();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clave actualizada')),
      );
      if (widget.obligatorio) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      } else {
        Navigator.of(context).pop();
      }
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
    return PopScope(
      canPop: !widget.obligatorio,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Cambiar clave'),
          automaticallyImplyLeading: !widget.obligatorio,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.obligatorio) ...[
                    const Text(
                      'Entraste con una clave temporal. '
                      'Debes cambiarla para continuar.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _actualCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: widget.obligatorio
                          ? 'Clave temporal'
                          : 'Clave actual',
                      prefixIcon: const Icon(Icons.lock_clock),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Escribe tu clave actual'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nuevaCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Clave nueva',
                      prefixIcon: Icon(Icons.lock),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Escribe la clave nueva';
                      if (v == _actualCtrl.text) {
                        return 'Debe ser distinta a la actual';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmarCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirmar clave nueva',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v != _nuevaCtrl.text ? 'Las claves no coinciden' : null,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _cargando ? null : _cambiar,
                    child: _cargando
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Cambiar clave'),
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