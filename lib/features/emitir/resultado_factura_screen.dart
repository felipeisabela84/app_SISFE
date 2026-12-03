import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';

class ResultadoFacturaScreen extends StatefulWidget {
  final Map<String, dynamic> factura;
  const ResultadoFacturaScreen({super.key, required this.factura});

  @override
  State<ResultadoFacturaScreen> createState() =>
      _ResultadoFacturaScreenState();
}

class _ResultadoFacturaScreenState extends State<ResultadoFacturaScreen> {
  late String _estado;
  late String _mensaje;
  bool _final = false;
  bool _agotado = false;
  String? _aviso;

  String get _id => widget.factura['id']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _estado = widget.factura['estado_dgii']?.toString() ?? 'enviado';
    _mensaje = widget.factura['mensaje_dgii']?.toString() ?? '';
    _consultar();
  }

  // Busca un campo en la respuesta, aunque venga dentro de otro objeto
  dynamic _campo(Map<String, dynamic> data, String clave) {
    if (data.containsKey(clave)) return data[clave];
    for (final k in ['estado', 'factura']) {
      final sub = data[k];
      if (sub is Map && sub.containsKey(clave)) return sub[clave];
    }
    return null;
  }

  Future<void> _consultar() async {
    for (var intento = 0; intento < 40; intento++) {
      if (!mounted) return;
      try {
        final data = await ApiClient.get('/facturas/$_id/estado');
        debugPrint('ESTADO: $data'); // temporal: para ver la respuesta real
        if (!mounted) return;
        final estado = _campo(data, 'estado_dgii')?.toString();
        final mensaje = _campo(data, 'mensaje_dgii')?.toString();
        final marca = _campo(data, 'es_final');
        final fin = marca is bool
            ? marca
            : const ['aceptado', 'rechazado', 'aceptado_condicional']
                .contains(estado);
        setState(() {
          if (estado != null) _estado = estado;
          if (mensaje != null) _mensaje = mensaje;
          _aviso = null;
          _final = fin;
        });
        if (fin) return;
      } catch (e) {
        if (!mounted) return;
        setState(() => _aviso = e is ApiException
            ? e.mensaje
            : 'Sin conexión. Reintentando...');
      }
      await Future.delayed(const Duration(seconds: 3));
    }
    if (mounted) setState(() => _agotado = true);
  }

  Widget _fila(String etiqueta, String valor) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 110, child: Text(etiqueta)),
            Expanded(
              child: Text(
                valor,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final f = widget.factura;
    IconData icono = Icons.hourglass_top;
    Color color = Colors.orange;
    String titulo = 'Esperando respuesta de la DGII...';
    if (_final) {
      final bien = _estado.toLowerCase().startsWith('aceptado');
      icono = bien ? Icons.check_circle : Icons.cancel;
      color = bien ? Colors.green : Theme.of(context).colorScheme.error;
      titulo = 'Factura $_estado';
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultado'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(icono, size: 72, color: color),
            const SizedBox(height: 12),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (!_final && !_agotado) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              const Text(
                'Consultando el estado cada 3 segundos...',
                textAlign: TextAlign.center,
              ),
            ],
            if (_aviso != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_aviso!, textAlign: TextAlign.center),
              ),
            if (_agotado)
              const Text(
                'La DGII aún no da una respuesta final. '
                'Revisa la factura más tarde en Mis facturas.',
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _fila('NCF', f['ncf']?.toString() ?? '-'),
                    _fila('Tipo', f['tipo_nombre']?.toString() ?? '-'),
                    _fila('Total', dinero((f['total'] as num?) ?? 0)),
                    _fila('Estado DGII', _estado),
                    if (_mensaje.isNotEmpty) _fila('Mensaje', _mensaje),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Nueva factura'),
            ),
          ],
        ),
      ),
    );
  }
}