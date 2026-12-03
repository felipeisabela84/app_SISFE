import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../core/storage_service.dart';

class RecoverScreen extends StatefulWidget {
  const RecoverScreen({super.key});

  @override
  State<RecoverScreen> createState() => _RecoverScreenState();
}

class _RecoverScreenState extends State<RecoverScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoCtrl = TextEditingController();
  bool _cargando = false;
  String? _claveTemporal;
  String? _mensaje;

  @override
  void dispose() {
    _correoCtrl.dispose();
    super.dispose();
  }

  Future<void> _generar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      final data = await ApiClient.post('/auth/reset', {
        'correo': _correoCtrl.text.trim(),
      });
      await StorageService.marcarCambioObligatorio();
      setState(() {
        _claveTemporal = data['clave_temporal']?.toString();
        _mensaje = data['mensaje']?.toString();
      });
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
      appBar: AppBar(title: const Text('Recuperar clave')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _claveTemporal == null ? _formulario() : _resultado(),
        ),
      ),
    );
  }

  Widget _formulario() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Escribe tu correo y te generamos una clave temporal.'),
          const SizedBox(height: 16),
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
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _cargando ? null : _generar,
            child: _cargando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Generar clave temporal'),
          ),
        ],
      ),
    );
  }

  Widget _resultado() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_mensaje != null) Text(_mensaje!),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Tu clave temporal es:'),
                const SizedBox(height: 8),
                SelectableText(
                  _claveTemporal!,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _claveTemporal!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Clave copiada')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Entra con esta clave. Después tendrás que cambiarla por una nueva.',
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Ir a iniciar sesión'),
        ),
      ],
    );
  }
}