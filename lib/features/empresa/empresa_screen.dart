import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/widgets/ui_helpers.dart';
import '../camara/foto_service.dart';
import '../comunidad/widgets/piezas.dart';

class Empresa {
  final bool configurada;
  final String nombre;
  final String nombreComercial;
  final String direccion;
  final String telefono;
  final String correo;
  final String sitioWeb;
  final String? logoUrl;
  final String logoPorDefectoUrl;
  final String? nota;

  const Empresa({
    required this.configurada,
    required this.nombre,
    required this.nombreComercial,
    required this.direccion,
    required this.telefono,
    required this.correo,
    required this.sitioWeb,
    required this.logoUrl,
    required this.logoPorDefectoUrl,
    required this.nota,
  });

  factory Empresa.fromJson(Map<String, dynamic> json) {
    String t(String k) => json[k]?.toString() ?? '';
    String? opcional(String k) => t(k).isEmpty ? null : t(k);
    return Empresa(
      configurada: json['configurada'] == true,
      nombre: t('nombre'),
      nombreComercial: t('nombre_comercial'),
      direccion: t('direccion'),
      telefono: t('telefono'),
      correo: t('correo'),
      sitioWeb: t('sitio_web'),
      logoUrl: opcional('logo_url'),
      logoPorDefectoUrl: t('logo_por_defecto_url'),
      nota: opcional('nota'),
    );
  }
}

/// Datos de la empresa y logo que se imprimen en los PDF
/// (`/empresa` y `/empresa/logo`).
class EmpresaScreen extends StatefulWidget {
  const EmpresaScreen({super.key});

  @override
  State<EmpresaScreen> createState() => _EmpresaScreenState();
}

class _EmpresaScreenState extends State<EmpresaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _comercial = TextEditingController();
  final _direccion = TextEditingController();
  final _telefono = TextEditingController();
  final _correo = TextEditingController();
  final _web = TextEditingController();
  Empresa? _empresa;
  bool _cargando = true;
  bool _ocupado = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _comercial,
      _direccion,
      _telefono,
      _correo,
      _web,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _aplicar(Empresa e) {
    _empresa = e;
    _nombre.text = e.nombre;
    _comercial.text = e.nombreComercial;
    _direccion.text = e.direccion;
    _telefono.text = e.telefono;
    _correo.text = e.correo;
    _web.text = e.sitioWeb;
  }

  Empresa _desde(Map<String, dynamic> data) => Empresa.fromJson(
    data['empresa'] is Map
        ? Map<String, dynamic>.from(data['empresa'] as Map)
        : <String, dynamic>{},
  );

  Future<void> _cargar() async {
    setState(() {
      _cargando = _empresa == null;
      _error = null;
    });
    try {
      final data = await ApiClient.get('/empresa');
      if (!mounted) return;
      setState(() {
        _aplicar(_desde(data));
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  /// Ejecuta una acción mostrando el estado "ocupado" y los errores de la API.
  Future<void> _hacer(Future<String?> Function() accion) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final mensaje = await accion();
      if (mounted && mensaje != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensaje)));
      }
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _guardar() => _hacer(() async {
    if (!(_formKey.currentState?.validate() ?? false)) return null;
    final data = await ApiClient.put('/empresa', {
      'nombre': _nombre.text.trim(),
      'nombre_comercial': _comercial.text.trim(),
      'direccion': _direccion.text.trim(),
      'telefono': _telefono.text.trim(),
      'correo': _correo.text.trim(),
      'sitio_web': _web.text.trim(),
    });
    if (mounted) setState(() => _aplicar(_desde(data)));
    return 'Datos de la empresa guardados';
  });

  Future<void> _subirLogo() => _hacer(() async {
    final ruta = await FotoService.elegir(context);
    if (ruta == null) return null;
    await ApiClient.subirArchivo('/empresa/logo', 'logo', ruta);
    await _cargar();
    return 'Logo actualizado';
  });

  Future<void> _quitarLogo() => _hacer(() async {
    await ApiClient.delete('/empresa/logo');
    await _cargar();
    return 'Logo eliminado';
  });

  Future<void> _restablecer() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer datos'),
        content: const Text(
          'Las facturas volverán a imprimir tu nombre y correo de usuario. '
          'El logo se conserva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await _hacer(() async {
      await ApiClient.delete('/empresa');
      await _cargar();
      return 'Datos restablecidos';
    });
  }

  String _urlAbsoluta(String url) => url.startsWith('http')
      ? url
      : '${Config.baseUrl.replaceFirst('/apix', '')}$url';

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    final e = _empresa;
    if (e == null) {
      return ErrorReintentar(
        mensaje: _error ?? 'No se pudo cargar tu empresa.',
        onReintentar: _cargar,
      );
    }
    final tema = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _cargar,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (!e.configurada)
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    color: tema.colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Tu empresa aún no está configurada. Tus facturas salen '
                        'con tu nombre de usuario y el logo por defecto.',
                        style: TextStyle(
                          color: tema.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ),
                  ),
                _logo(context, e),
                const SizedBox(height: 20),
                _campo(
                  _nombre,
                  'Razón social',
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.length < 2) return 'Escribe al menos 2 caracteres';
                    if (t.length > 120) return 'Máximo 120 caracteres';
                    return null;
                  },
                ),
                _campo(_comercial, 'Nombre comercial', max: 120),
                _campo(_direccion, 'Dirección', max: 250),
                _campo(
                  _telefono,
                  'Teléfono',
                  teclado: TextInputType.phone,
                  max: 30,
                ),
                _campo(
                  _correo,
                  'Correo',
                  teclado: TextInputType.emailAddress,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return null;
                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)
                        ? null
                        : 'Escribe un correo válido';
                  },
                ),
                _campo(
                  _web,
                  'Sitio web',
                  teclado: TextInputType.url,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return null;
                    final uri = Uri.tryParse(t);
                    return (uri != null &&
                            uri.hasScheme &&
                            uri.host.isNotEmpty &&
                            t.startsWith('http'))
                        ? null
                        : 'Debe empezar con http:// o https://';
                  },
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _ocupado ? null : _guardar,
                  icon: _ocupado
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: const Text('Guardar datos'),
                ),
                if (e.configurada) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _ocupado ? null : _restablecer,
                    icon: const Icon(Icons.restore),
                    label: const Text('Restablecer a mis datos de usuario'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _campo(
    TextEditingController c,
    String etiqueta, {
    TextInputType? teclado,
    int? max,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        keyboardType: teclado,
        maxLength: max,
        decoration: InputDecoration(
          labelText: etiqueta,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        validator: validator,
      ),
    );
  }

  Widget _logo(BuildContext context, Empresa e) {
    final url = e.logoUrl ?? e.logoPorDefectoUrl;
    return Column(
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: url.isEmpty
              ? const Icon(Icons.business, size: 56)
              : ImagenRed(url: _urlAbsoluta(url), proporcion: 1),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _ocupado ? null : _subirLogo,
              icon: const Icon(Icons.upload),
              label: Text(e.logoUrl == null ? 'Subir logo' : 'Cambiar logo'),
            ),
            if (e.logoUrl != null)
              TextButton.icon(
                onPressed: _ocupado ? null : _quitarLogo,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Quitar logo'),
              ),
          ],
        ),
      ],
    );
  }
}
