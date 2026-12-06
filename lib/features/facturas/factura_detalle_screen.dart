import 'dart:io';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../camara/adjuntos_screen.dart';
import '../comunidad/formato.dart';
import '../comunidad/widgets/piezas.dart';

/// Color del estado de la factura: verde = aceptada, naranja = enviada,
/// rojo = rechazada.
Color colorEstadoFactura(String estado) {
  switch (estado) {
    case 'aceptado':
    case 'aceptado_obs':
      return Colors.green;
    case 'rechazado':
      return Colors.red;
    case 'enviado':
      return Colors.orange;
    default:
      return Colors.blueGrey;
  }
}

String nombreEstadoFactura(String estado) {
  switch (estado) {
    case 'aceptado':
      return 'Aceptada';
    case 'aceptado_obs':
      return 'Aceptada con observaciones';
    case 'rechazado':
      return 'Rechazada';
    case 'enviado':
      return 'Enviada, en proceso';
    default:
      return estado.isEmpty ? 'Sin estado' : estado;
  }
}

/// Detalle de una factura (`GET /facturas/{id}`): items, estado, ubicación,
/// notas relacionadas, PDF, compartir y adjuntos.
class FacturaDetalleScreen extends StatefulWidget {
  final String facturaId;
  final String ncf;

  const FacturaDetalleScreen({super.key, required this.facturaId, this.ncf = ''});

  @override
  State<FacturaDetalleScreen> createState() => _FacturaDetalleScreenState();
}

class _FacturaDetalleScreenState extends State<FacturaDetalleScreen> {
  Map<String, dynamic>? _factura;
  bool _cargando = true;
  String? _error;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _factura == null;
      _error = null;
    });
    try {
      final data = await ApiClient.get('/facturas/${widget.facturaId}');
      final f = data['factura'];
      if (!mounted) return;
      if (f is! Map) throw ApiException('La API no devolvió la factura.');
      setState(() {
        _factura = Map<String, dynamic>.from(f);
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

  String get _ncf => _factura?['ncf']?.toString() ?? widget.ncf;

  Future<void> _verPdf() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final bytes = await ApiClient.descargarPdf('/facturas/${widget.facturaId}/pdf');
      final dir = await getTemporaryDirectory();
      final nombre = (_ncf.isEmpty ? widget.facturaId : _ncf).replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final archivo = File('${dir.path}/factura_$nombre.pdf');
      await archivo.writeAsBytes(bytes, flush: true);
      final r = await OpenFilex.open(archivo.path, type: 'application/pdf');
      if (mounted && r.type != ResultType.done) {
        mostrarError(context, 'No se pudo abrir el PDF: ${r.message}');
      }
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _compartir() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    Map<String, dynamic>? enlace;
    try {
      enlace = await ApiClient.post('/facturas/${widget.facturaId}/compartir', {
        'horas': 24,
      });
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
    if (enlace == null || !mounted) return;
    final datos = enlace;
    final url = datos['url']?.toString() ?? '';
    final whatsapp = datos['whatsapp_url']?.toString() ?? '';
    final correo = datos['mailto_url']?.toString() ?? '';
    final expira = datos['expira']?.toString() ?? '';

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Compartir factura',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                expira.isEmpty
                    ? 'El enlace dura 24 horas.'
                    : 'El enlace vence el ${fechaHora(expira)}.',
              ),
              const SizedBox(height: 8),
              if (whatsapp.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.chat),
                  title: const Text('Enviar por WhatsApp'),
                  onTap: () {
                    Navigator.pop(ctx);
                    abrirEnlace(context, whatsapp);
                  },
                ),
              if (correo.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.email),
                  title: const Text('Enviar por correo'),
                  onTap: () {
                    Navigator.pop(ctx);
                    abrirEnlace(context, correo);
                  },
                ),
              if (url.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Copiar enlace'),
                  subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () async {
                    final mensajero = ScaffoldMessenger.of(context);
                    Navigator.pop(ctx);
                    await Clipboard.setData(ClipboardData(text: url));
                    mensajero.showSnackBar(
                      const SnackBar(content: Text('Enlace copiado')),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _adjuntos() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdjuntosScreen(facturaId: widget.facturaId, ncf: _ncf),
      ),
    );
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_ncf.isEmpty ? 'Factura' : _ncf)),
      body: _cuerpo(context),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Cargando();
    final f = _factura;
    if (f == null) {
      return ErrorReintentar(
        mensaje: _error ?? 'No se pudo cargar la factura.',
        onReintentar: _cargar,
      );
    }
    final tema = Theme.of(context);
    final estado = f['estado_dgii']?.toString() ?? '';
    final color = colorEstadoFactura(estado);
    final receptor = f['receptor'] is Map ? Map<String, dynamic>.from(f['receptor'] as Map) : <String, dynamic>{};
    final emisor = f['emisor'] is Map ? Map<String, dynamic>.from(f['emisor'] as Map) : <String, dynamic>{};
    final items = (f['items'] as List? ?? []).whereType<Map>().toList();
    final relacionadas = (f['notas_relacionadas'] as List? ?? []).whereType<Map>().toList();
    final adjuntos = (f['adjuntos'] as List? ?? []).length;
    final ubicacion = f['ubicacion'] is Map ? Map<String, dynamic>.from(f['ubicacion'] as Map) : null;
    final mensaje = f['mensaje_dgii']?.toString() ?? '';
    final notas = f['notas']?.toString() ?? '';
    double num_(dynamic v) => (v as num?)?.toDouble() ?? 0;

    return RefreshIndicator(
      onRefresh: _cargar,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f['tipo_nombre']?.toString() ?? 'Factura',
                        style: tema.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            avatar: Icon(Icons.circle, size: 12, color: color),
                            label: Text(nombreEstadoFactura(estado)),
                          ),
                          if (f['anulada'] == true)
                            const Chip(label: Text('Anulada')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Fecha: ${fechaCorta(f['fecha_emision']?.toString() ?? '')}'),
                      if (mensaje.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          mensaje,
                          style: TextStyle(color: estado == 'rechazado' ? Colors.red : null),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _seccion(tema, 'Emisor y receptor'),
              _fila('Emisor', emisor['razon_social']?.toString() ?? '—'),
              _fila('RNC emisor', emisor['rnc']?.toString() ?? '—'),
              _fila('Receptor', receptor['razon_social']?.toString() ?? 'Consumidor final'),
              if ((receptor['rnc']?.toString() ?? '').isNotEmpty)
                _fila('RNC receptor', receptor['rnc'].toString()),
              const SizedBox(height: 12),
              _seccion(tema, 'Detalle'),
              for (final i in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(i['descripcion']?.toString() ?? ''),
                  subtitle: Text(
                    '${i['cantidad']} x ${dinero(num_(i['precio_unitario']))}'
                    '  ·  ITBIS ${i['tasa_itbis']}%',
                  ),
                  trailing: Text(dinero(num_(i['subtotal']) + num_(i['itbis']))),
                ),
              const Divider(),
              _fila('Subtotal', dinero(num_(f['subtotal']))),
              _fila('ITBIS', dinero(num_(f['total_itbis']))),
              _fila('Total', dinero(num_(f['total'])), fuerte: true),
              if (notas.isNotEmpty) ...[
                const SizedBox(height: 12),
                _seccion(tema, 'Notas'),
                Text(notas),
              ],
              if (relacionadas.isNotEmpty) ...[
                const SizedBox(height: 12),
                _seccion(tema, 'Notas de crédito y débito'),
                for (final n in relacionadas)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.receipt),
                    title: Text(n['ncf']?.toString() ?? ''),
                    subtitle: Text(n['tipo_nombre']?.toString() ?? ''),
                    trailing: n['total'] == null ? null : Text(dinero(num_(n['total']))),
                  ),
              ],
              if (ubicacion != null) ...[
                const SizedBox(height: 12),
                _seccion(tema, 'Ubicación de emisión'),
                Text('${ubicacion['latitud']}, ${ubicacion['longitud']}'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => abrirEnlace(
                      context,
                      'https://www.google.com/maps?q=${ubicacion['latitud']},${ubicacion['longitud']}',
                    ),
                    icon: const Icon(Icons.map),
                    label: const Text('Ver en el mapa'),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _ocupado ? null : _verPdf,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Ver PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _ocupado ? null : _compartir,
                    icon: const Icon(Icons.share),
                    label: const Text('Compartir'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _ocupado ? null : _adjuntos,
                    icon: const Icon(Icons.attach_file),
                    label: Text(adjuntos == 0 ? 'Adjuntos' : 'Adjuntos ($adjuntos)'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _seccion(ThemeData tema, String titulo) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      titulo,
      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
  );

  Widget _fila(String etiqueta, String valor, {bool fuerte = false}) {
    final estilo = fuerte ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(etiqueta, style: estilo),
          const SizedBox(width: 16),
          Flexible(child: Text(valor, textAlign: TextAlign.end, style: estilo)),
        ],
      ),
    );
  }
}
