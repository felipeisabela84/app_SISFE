import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../comunidad/formato.dart';
import '../comunidad/widgets/piezas.dart';
import 'foto_service.dart';

const _categorias = {
  'recibo': 'Recibo',
  'firma': 'Firma del cliente',
  'foto': 'Foto',
  'otro': 'Otro',
};

class Adjunto {
  final String id;
  final String categoria;
  final String descripcion;
  final String url;
  final String creado;

  const Adjunto({
    required this.id,
    required this.categoria,
    required this.descripcion,
    required this.url,
    required this.creado,
  });

  factory Adjunto.fromJson(Map<String, dynamic> json) => Adjunto(
    id: json['id']?.toString() ?? '',
    categoria: json['categoria']?.toString() ?? 'otro',
    descripcion: json['descripcion']?.toString() ?? '',
    url: json['url']?.toString() ?? '',
    creado: json['creado']?.toString() ?? '',
  );
}

/// Fotos adjuntas a una factura: recibo, firma del cliente, etc.
/// (`/facturas/{id}/adjuntos`, máximo 5 por factura).
class AdjuntosScreen extends StatefulWidget {
  final String facturaId;
  final String ncf;

  const AdjuntosScreen({super.key, required this.facturaId, this.ncf = ''});

  static const maximo = 5;

  @override
  State<AdjuntosScreen> createState() => _AdjuntosScreenState();
}

class _AdjuntosScreenState extends State<AdjuntosScreen> {
  List<Adjunto> _adjuntos = [];
  bool _cargando = true;
  bool _subiendo = false;
  String? _error;

  String get _ruta => '/facturas/${widget.facturaId}/adjuntos';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _adjuntos.isEmpty;
      _error = null;
    });
    try {
      final data = await ApiClient.get(_ruta);
      final lista = data['adjuntos'];
      if (!mounted) return;
      setState(() {
        _adjuntos = lista is List
            ? lista
                  .whereType<Map>()
                  .map((a) => Adjunto.fromJson(Map<String, dynamic>.from(a)))
                  .toList()
            : [];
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

  Future<void> _agregar() async {
    if (_subiendo) return;
    if (_adjuntos.length >= AdjuntosScreen.maximo) {
      mostrarError(
        context,
        'Esta factura ya tiene ${AdjuntosScreen.maximo} adjuntos.',
      );
      return;
    }
    try {
      final ruta = await FotoService.elegir(context);
      if (ruta == null || !mounted) return;
      final datos = await _pedirDatos();
      if (datos == null) return;
      setState(() => _subiendo = true);
      await ApiClient.subirArchivo(_ruta, 'archivo', ruta, campos: datos);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Adjunto guardado')));
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  Future<Map<String, String>?> _pedirDatos() {
    return showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _DatosAdjunto(),
    );
  }

  Future<void> _eliminar(Adjunto a) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar adjunto'),
        content: const Text('Se borrará la foto de esta factura.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await ApiClient.delete('$_ruta/${a.id}');
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.ncf.isEmpty ? 'Adjuntos' : 'Adjuntos ${widget.ncf}';
    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _subiendo ? null : _agregar,
        icon: _subiendo
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add_a_photo),
        label: const Text('Agregar foto'),
      ),
      body: _cuerpo(context),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null && _adjuntos.isEmpty) {
      return ErrorReintentar(mensaje: _error!, onReintentar: _cargar);
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: _adjuntos.isEmpty
          ? const EstadoVacio(
              icono: Icons.photo_library_outlined,
              mensaje:
                  'Esta factura no tiene fotos adjuntas.\n'
                  'Agrega el recibo o la firma del cliente.',
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: _adjuntos.length,
                  itemBuilder: (context, i) => _tarjeta(_adjuntos[i]),
                ),
              ),
            ),
    );
  }

  Widget _tarjeta(Adjunto a) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ImagenRed(url: a.url, proporcion: 4 / 3),
          ListTile(
            title: Text(_categorias[a.categoria] ?? a.categoria),
            subtitle: Text(
              [
                if (a.descripcion.isNotEmpty) a.descripcion,
                fechaHora(a.creado),
              ].where((t) => t.isNotEmpty).join('\n'),
            ),
            trailing: IconButton(
              tooltip: 'Eliminar adjunto',
              icon: Icon(Icons.delete_outline, color: tema.colorScheme.error),
              onPressed: () => _eliminar(a),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pide la categoría y una descripción opcional del adjunto.
class _DatosAdjunto extends StatefulWidget {
  const _DatosAdjunto();

  @override
  State<_DatosAdjunto> createState() => _DatosAdjuntoState();
}

class _DatosAdjuntoState extends State<_DatosAdjunto> {
  final _descripcion = TextEditingController();
  String _categoria = 'recibo';

  @override
  void dispose() {
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Datos del adjunto'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _categoria,
              decoration: const InputDecoration(
                labelText: 'Categoría',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final e in _categorias.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _categoria = v ?? 'otro'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descripcion,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop({
            'categoria': _categoria,
            if (_descripcion.text.trim().isNotEmpty)
              'descripcion': _descripcion.text.trim(),
          }),
          child: const Text('Subir'),
        ),
      ],
    );
  }
}
