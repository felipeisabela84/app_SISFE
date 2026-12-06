import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../facturas/factura_detalle_screen.dart';

/// Verificar una factura: escanea el QR del PDF con la cámara o escribe el
/// e-NCF (`GET /facturas/verificar`).
class VerificarScreen extends StatefulWidget {
  const VerificarScreen({super.key});

  @override
  State<VerificarScreen> createState() => _VerificarScreenState();
}

class _VerificarScreenState extends State<VerificarScreen> {
  final _texto = TextEditingController();
  Map<String, dynamic>? _resultado;
  String? _error;
  bool _cargando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _escanear() async {
    final leido = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const EscanerQrScreen()));
    if (leido == null || !mounted) return;
    _texto.text = leido;
    await _verificar();
  }

  Future<void> _verificar() async {
    final t = _texto.text.trim();
    if (t.isEmpty) {
      setState(() {
        _resultado = null;
        _error = 'Escribe el e-NCF o escanea el QR de la factura.';
      });
      return;
    }
    // Un QR de la DGII es una URL; si no, se toma como e-NCF.
    final parametros = t.startsWith('http')
        ? {'qr': t}
        : {'ncf': t.toUpperCase()};
    setState(() {
      _cargando = true;
      _error = null;
      _resultado = null;
    });
    try {
      final data = await ApiClient.get(
        '/facturas/verificar?${Uri(queryParameters: parametros).query}',
      );
      if (!mounted) return;
      setState(() => _resultado = data);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Comprueba que una factura es auténtica comparando su código '
              'QR con lo emitido.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _cargando ? null : _escanear,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Escanear QR con la cámara'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _texto,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Texto del QR o e-NCF',
                hintText: 'E310000000001',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _verificar(),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _cargando ? null : _verificar,
              child: _cargando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verificar'),
            ),
            const SizedBox(height: 16),
            if (_error != null) _mensajeError(context, _error!),
            if (_resultado != null) _tarjetaResultado(context, _resultado!),
          ],
        ),
      ),
    );
  }

  Widget _mensajeError(BuildContext context, String mensaje) {
    final esquema = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: esquema.errorContainer,
      child: ListTile(
        leading: Icon(Icons.error_outline, color: esquema.onErrorContainer),
        title: Text(mensaje, style: TextStyle(color: esquema.onErrorContainer)),
      ),
    );
  }

  static const _coincidencias = {
    'rnc_emisor': 'RNC del emisor',
    'monto_total': 'Monto total',
    'codigo_seguridad': 'Código de seguridad',
    'fecha_emision': 'Fecha de emisión',
  };

  Widget _tarjetaResultado(BuildContext context, Map<String, dynamic> r) {
    final valida = r['valida'] == true;
    final color = valida ? Colors.green : Colors.red;
    final tema = Theme.of(context);
    final factura = r['factura'] is Map
        ? Map<String, dynamic>.from(r['factura'] as Map)
        : null;
    final coinc = r['coincidencias'] is Map
        ? Map<String, dynamic>.from(r['coincidencias'] as Map)
        : <String, dynamic>{};
    final receptor = factura?['receptor'];
    final razon = receptor is Map
        ? (receptor['razon_social']?.toString() ?? '')
        : '';
    final total = factura?['total'];

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(valida ? Icons.verified : Icons.cancel, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    valida ? 'Factura válida' : 'Factura no válida',
                    style: tema.textTheme.titleMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(r['mensaje']?.toString() ?? ''),
            if (r['ncf'] != null) ...[
              const SizedBox(height: 8),
              Text(
                'e-NCF: ${r['ncf']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            if (factura != null) ...[
              if (razon.isNotEmpty) Text('Cliente: $razon'),
              if (total is num) Text('Total: ${dinero(total)}'),
              if (factura['fecha_emision'] != null)
                Text('Emitida: ${factura['fecha_emision']}'),
              if (r['es_mia'] == true && factura['id'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FacturaDetalleScreen(
                          facturaId: factura['id'].toString(),
                          ncf: r['ncf']?.toString() ?? '',
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('Abrir mi factura'),
                  ),
                ),
            ],
            if (coinc.isNotEmpty) ...[
              const Divider(height: 24),
              for (final e in _coincidencias.entries)
                if (coinc.containsKey(e.key))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          coinc[e.key] == true ? Icons.check : Icons.close,
                          size: 18,
                          color: coinc[e.key] == true
                              ? Colors.green
                              : Colors.red,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(e.value)),
                      ],
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cámara que lee un código QR y devuelve su texto al cerrarse.
class EscanerQrScreen extends StatefulWidget {
  const EscanerQrScreen({super.key});

  @override
  State<EscanerQrScreen> createState() => _EscanerQrScreenState();
}

class _EscanerQrScreenState extends State<EscanerQrScreen> {
  final _controlador = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _listo = false;

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  void _alDetectar(BarcodeCapture captura) {
    if (_listo) return;
    for (final codigo in captura.barcodes) {
      final valor = codigo.rawValue;
      if (valor != null && valor.isNotEmpty) {
        _listo = true;
        Navigator.of(context).pop(valor);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear QR'),
        actions: [
          IconButton(
            tooltip: 'Linterna',
            icon: const Icon(Icons.flashlight_on),
            onPressed: _controlador.toggleTorch,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controlador,
            onDetect: _alDetectar,
            errorBuilder: (context, error) {
              final denegado =
                  error.errorCode == MobileScannerErrorCode.permissionDenied;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    denegado
                        ? 'No hay permiso para usar la cámara. '
                              'Actívalo en los ajustes de la app.'
                        : 'No se pudo iniciar la cámara.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            },
          ),
          // Marco guía para apuntar al QR.
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Apunta al código QR de la factura',
                style: TextStyle(
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 6)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
