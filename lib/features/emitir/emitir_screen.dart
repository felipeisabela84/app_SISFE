import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../models/calculo_factura.dart';
import '../../models/cliente.dart';
import '../../models/producto.dart';
import 'selectores.dart';
import '../../core/ubicacion_service.dart';
import 'resultado_factura_screen.dart';


class _Linea {
  final Producto producto;
  int cantidad = 1;
  _Linea(this.producto);
}

class EmitirScreen extends StatefulWidget {
  const EmitirScreen({super.key});

  @override
  State<EmitirScreen> createState() => _EmitirScreenState();
}

class _EmitirScreenState extends State<EmitirScreen> {
  String _tipo = '32';
  Cliente? _cliente;
  final List<_Linea> _lineas = [];
  CalculoFactura? _calculo;
  bool _calculando = false;
  String? _errorCalculo;
  int _version = 0;
  bool _emitiendo = false;

  Map<String, dynamic> _cuerpoBase() => {
        'tipo_ecf': _tipo,
        'cliente_id': _cliente?.id,
        'items': _lineas
            .map((l) => {'producto_id': l.producto.id, 'cantidad': l.cantidad})
            .toList(),
      };

  Future<void> _recalcular() async {
    final miVersion = ++_version;
    if (_lineas.isEmpty) {
      setState(() {
        _calculo = null;
        _errorCalculo = null;
        _calculando = false;
      });
      return;
    }
    setState(() {
      _calculando = true;
      _errorCalculo = null;
    });
    try {
      final data = await ApiClient.post('/facturas/calcular', _cuerpoBase());
      if (!mounted || miVersion != _version) return;
      setState(() => _calculo = CalculoFactura.fromJson(data));
    } catch (e) {
      if (!mounted || miVersion != _version) return;
      setState(() {
        _calculo = null;
        _errorCalculo = e is ApiException
            ? e.mensaje
            : 'No se pudo conectar. Revisa tu internet.';
      });
    } finally {
      if (mounted && miVersion == _version) {
        setState(() => _calculando = false);
      }
    }
  }

  Future<void> _elegirCliente() async {
    final c = await elegirCliente(context);
    if (c == null) return;
    setState(() => _cliente = c);
    _recalcular();
  }

  Future<void> _agregarProducto() async {
    final p = await elegirProducto(context);
    if (p == null) return;
    final i = _lineas.indexWhere((l) => l.producto.id == p.id);
    setState(() {
      if (i >= 0) {
        _lineas[i].cantidad++;
      } else {
        _lineas.add(_Linea(p));
      }
    });
    _recalcular();
  }

  void _cambiarCantidad(int i, int delta) {
    setState(() => _lineas[i].cantidad += delta);
    _recalcular();
  }

  void _quitar(int i) {
    setState(() => _lineas.removeAt(i));
    _recalcular();
  }

  bool get _puedeEmitir {
    if (_calculo?.validaParaEmitir != true) return false;
    if (_tipo == '31') return _cliente != null && _cliente!.rnc.isNotEmpty;
    return true;
  }

  Future<void> _emitir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Emitir factura?'),
        content: Text(
          'Total: ${dinero(_calculo?.total ?? 0)}\n'
          'Se enviará a la DGII (ambiente de pruebas).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Emitir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _emitiendo = true);
    try {
      final pos = await UbicacionService.obtener();
      final cuerpo = _cuerpoBase()
        ..['latitud'] = pos.latitude
        ..['longitud'] = pos.longitude;
      if (_tipo == '31' && _cliente != null) {
        cuerpo['rnc_receptor'] = _cliente!.rnc;
        cuerpo['razon_social_receptor'] = _cliente!.nombre;
      }
      final data = await ApiClient.post('/facturas', cuerpo);
      final factura = data['factura'];
      if (factura is! Map<String, dynamic>) {
        throw ApiException('La API no devolvió la factura emitida');
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultadoFacturaScreen(factura: factura),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lineas.clear();
        _cliente = null;
        _calculo = null;
        _errorCalculo = null;
      });
    } catch (e) {
      if (mounted) {
        mostrarError(
          context,
          (e is ApiException || e is UbicacionException)
              ? e
              : 'No se pudo emitir. Revisa tu internet.',
        );
      }
    } finally {
      if (mounted) setState(() => _emitiendo = false);
    }
  }

  Widget _tarjetaCliente() {
    final requerido = _tipo == '31';
    String? subtitulo;
    if (_cliente != null) {
      subtitulo = _cliente!.rnc.isEmpty
          ? (requerido
              ? 'Este cliente no tiene RNC y el tipo 31 lo exige'
              : 'Sin RNC')
          : 'RNC ${_cliente!.rnc}';
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.person),
        title: Text(
          _cliente?.nombre ??
              (requerido
                  ? 'Elige un cliente (obligatorio)'
                  : 'Sin cliente (consumidor final)'),
        ),
        subtitle: subtitulo == null ? null : Text(subtitulo),
        trailing: _cliente == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() => _cliente = null);
                  _recalcular();
                },
              ),
        onTap: _elegirCliente,
      ),
    );
  }

  Widget _tarjetaLinea(int i) {
    final l = _lineas[i];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.producto.nombre,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${dinero(l.producto.precio)} · ITBIS '
                    '${l.producto.tasaItbis.toStringAsFixed(0)}%',
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: l.cantidad > 1 ? () => _cambiarCantidad(i, -1) : null,
            ),
            Text('${l.cantidad}', style: Theme.of(context).textTheme.titleMedium),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _cambiarCantidad(i, 1),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _quitar(i),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionProductos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Productos', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: _agregarProducto,
              icon: const Icon(Icons.add),
              label: const Text('Agregar'),
            ),
          ],
        ),
        if (_lineas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('Aún no hay productos en la factura')),
          ),
        for (var i = 0; i < _lineas.length; i++) _tarjetaLinea(i),
      ],
    );
  }

  List<Widget> _filasTotales(CalculoFactura c) {
    Widget fila(String t, double v, {bool fuerte = false}) {
      final estilo = fuerte ? Theme.of(context).textTheme.titleMedium : null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(t, style: estilo), Text(dinero(v), style: estilo)],
        ),
      );
    }

    return [
      fila('Subtotal', c.subtotal),
      if (c.descuentos > 0) fila('Descuentos', c.descuentos),
      fila('ITBIS', c.totalItbis),
      const Divider(),
      fila('Total', c.total, fuerte: true),
      const SizedBox(height: 8),
      if (c.envioDgii.isNotEmpty) Text('Envío a la DGII: ${c.envioDgii}'),
      for (final a in c.avisos)
        Row(
          children: [
            const Icon(Icons.warning_amber, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(a)),
          ],
        ),
      if (!c.validaParaEmitir)
        const Text('La API indica que todavía no se puede emitir esta factura.'),
    ];
  }

  Widget _tarjetaTotales() {
    if (_lineas.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Totales', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_calculando) const LinearProgressIndicator(),
            if (_errorCalculo != null)
              Text(
                _errorCalculo!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_calculo != null) ..._filasTotales(_calculo!),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: '32', label: Text('32 · Consumo')),
            ButtonSegment(value: '31', label: Text('31 · Crédito fiscal')),
          ],
          selected: {_tipo},
          onSelectionChanged: (s) {
            setState(() => _tipo = s.first);
            _recalcular();
          },
        ),
        const SizedBox(height: 16),
        _tarjetaCliente(),
        const SizedBox(height: 16),
        _seccionProductos(),
        const SizedBox(height: 16),
        _tarjetaTotales(),
        const SizedBox(height: 16),
          FilledButton.icon(
          onPressed: (_puedeEmitir && !_emitiendo) ? _emitir : null,
          icon: _emitiendo
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send),
          label: Text(_emitiendo ? 'Emitiendo...' : 'Emitir factura'),
        ),
      ],
    );
  }
}