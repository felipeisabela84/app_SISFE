
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../core/ubicacion_service.dart';
import '../../models/cliente.dart';
import '../../models/producto.dart';
import 'selectores.dart';
import 'resultado_factura_screen.dart';
import 'calcular_service.dart';

class _Linea {
  final Producto producto;
  int cantidad = 1;

  _Linea(this.producto,);

  double get subtotal => producto.precio * cantidad;

  double get itbis => subtotal * producto.tasaItbis / 100;

  double get total => subtotal + itbis;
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

  bool _emitiendo = false;


  double get _subtotal =>
      _lineas.fold(0, (suma, linea) => suma + linea.subtotal);

  double get _totalItbis =>
      _lineas.fold(0, (suma, linea) => suma + linea.itbis);

  double get _total => _subtotal + _totalItbis;

  bool get _puedeEmitir {
    if (_lineas.isEmpty || _emitiendo) return false;

    if (_tipo == '31') {
      return _cliente != null && _cliente!.rnc.trim().isNotEmpty;
    }

    return true;
  }


  Map<String, dynamic> _cuerpoBase() {
    final cuerpo = <String, dynamic>{
      'tipo_ecf': _tipo,
      'items': _lineas.map((linea) {
        final p = linea.producto;

        return {
          'descripcion': p.nombre,
          'cantidad': linea.cantidad,
          'precio_unitario': p.precio,
          'tasa_itbis': p.tasaItbis,
          'bien_servicio': p.bienServicio,
        };
      }).toList(),
    };

    if (_cliente != null) {
      if (_cliente!.rnc.trim().isNotEmpty) {
        cuerpo['rnc_receptor'] = _cliente!.rnc.trim();
      }

      cuerpo['razon_social_receptor'] = _cliente!.nombre;
    }

    return cuerpo;
  }


  Future<void> _elegirCliente() async {
    final cliente = await elegirCliente(context);

    if (!mounted || cliente == null) return;

    setState(() => _cliente = cliente);
  }


  Future<void> _agregarProducto() async {
    final producto = await elegirProducto(context);

    if (!mounted || producto == null) return;

    final indice = _lineas.indexWhere(
      (linea) => linea.producto.id == producto.id,
    );

    setState(() {
      if (indice >= 0) {
        _lineas[indice].cantidad++;
      } else {
        _lineas.add(_Linea(producto));
      }
    });
  }

  void _cambiarCantidad(int indice, int cambio) {
    if (indice < 0 || indice >= _lineas.length) return;

    setState(() {
      _lineas[indice].cantidad += cambio;

      if (_lineas[indice].cantidad <= 0) {
        _lineas.removeAt(indice);
      }
    });
  }
  void _quitar(int indice) {
    setState(() => _lineas.removeAt(indice));
  }

  Future<void> _emitir() async {
    if (!_puedeEmitir) return;

    // Totales oficiales de la API (POST /facturas/calcular).
    setState(() => _emitiendo = true);
    final calculo = await calcularAntesDeEmitir(context, _cuerpoBase());
    if (!mounted) return;
    setState(() => _emitiendo = false);
    if (calculo == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Emitir factura?'),
        content: Text(
          'Subtotal: ${dinero(calculo.subtotal)}\n'
          'ITBIS: ${dinero(calculo.totalItbis)}\n'
          'Total: ${dinero(calculo.total)}\n'
          '${calculo.avisos.map((a) => '\n• $a').join()}\n\n'
          'Se enviará la factura a la DGII.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Emitir'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _emitiendo = true);

    try {
      // Obtener ubicación del dispositivo.
      final posicion = await UbicacionService.obtener();

      if (!mounted) return;

      // Construir solicitud.
      final cuerpo = _cuerpoBase()
        ..['latitud'] = posicion.latitude
        ..['longitud'] = posicion.longitude;

      // Enviar factura.
      final data = await ApiClient.post('/facturas', cuerpo);

      // La API puede devolver la factura dentro de "factura".
      final resultado = data['factura'] ?? data;

      if (resultado is! Map) {
        throw ApiException(
          'La API no devolvió los datos de la factura.',
        );
      }

      final factura = Map<String, dynamic>.from(resultado);

      if (!mounted) return;

      // Mostrar resultado de emisión.
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultadoFacturaScreen(
            factura: factura,
          ),
        ),
      );

      if (!mounted) return;

      setState(() {
        _lineas.clear();
        _cliente = null;
        _tipo = '32';
      });
    } catch (e) {
      if (!mounted) return;

      mostrarError(
        context,
        (e is ApiException || e is UbicacionException)
            ? e
            : 'No se pudo emitir la factura. Revisa tu conexión.',
      );
    } finally {
      if (mounted) {
        setState(() => _emitiendo = false);
      }
    }
  }

  Widget _tarjetaCliente() {
    final requiereCliente = _tipo == '31';

    String? subtitulo;

    if (_cliente != null) {
      subtitulo = _cliente!.rnc.isEmpty
          ? 'Este cliente no tiene RNC'
          : 'RNC: ${_cliente!.rnc}';
    }

    return Card(
      child: ListTile(
        leading: const Icon(Icons.person_outline),
        title: Text(
          _cliente?.nombre ??
              (requiereCliente
                  ? 'Selecciona un cliente (obligatorio)'
                  : 'Consumidor final'),
        ),
        subtitle: subtitulo == null ? null : Text(subtitulo),
        trailing: _cliente == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: 'Quitar cliente',
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() => _cliente = null);
                },
              ),
        onTap: _elegirCliente,
      ),
    );
  }

  Widget _tarjetaLinea(int indice) {
    final linea = _lineas[indice];
    final producto = linea.producto;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    producto.nombre,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Eliminar producto',
                  onPressed: () => _quitar(indice),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),

            Text(
              '${dinero(producto.precio)} por unidad',
            ),

            Text(
              'ITBIS: ${producto.tasaItbis.toStringAsFixed(0)}%',
            ),

            const Divider(),

            Row(
              children: [
                IconButton(
                  onPressed: linea.cantidad > 1
                      ? () => _cambiarCantidad(indice, -1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),

                Text(
                  '${linea.cantidad}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),

                IconButton(
                  onPressed: () => _cambiarCantidad(indice, 1),
                  icon: const Icon(Icons.add_circle_outline),
                ),

                const Spacer(),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Total de línea'),
                    Text(
                      dinero(linea.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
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
            Text(
              'Productos y servicios',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: _agregarProducto,
              icon: const Icon(Icons.add),
              label: const Text('Agregar'),
            ),
          ],
        ),

        const SizedBox(height: 8),

        if (_lineas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'Todavía no hay productos en la factura.',
              ),
            ),
          ),

        for (var i = 0; i < _lineas.length; i++)
          _tarjetaLinea(i),
      ],
    );
  }

  Widget _filaTotal(
    String titulo,
    double valor, {
    bool destacado = false,
  }) {
    final estilo = destacado
        ? Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            )
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titulo, style: estilo),
          Text(dinero(valor), style: estilo),
        ],
      ),
    );
  }

  Widget _tarjetaTotales() {
    if (_lineas.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Resumen de factura',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 12),

            _filaTotal('Subtotal', _subtotal),

            _filaTotal('ITBIS', _totalItbis),

            const Divider(),

            _filaTotal(
              'Total a pagar',
              _total,
              destacado: true,
            ),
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
        Text(
          'Tipo de comprobante electrónico',
          style: Theme.of(context).textTheme.titleMedium,
        ),

        const SizedBox(height: 10),

        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: '32',
              label: Text('32 · Consumo'),
            ),
            ButtonSegment(
              value: '31',
              label: Text('31 · Crédito fiscal'),
            ),
          ],
          selected: {_tipo},
          onSelectionChanged: (seleccion) {
            setState(() => _tipo = seleccion.first);
          },
        ),

        const SizedBox(height: 16),

        _tarjetaCliente(),

        const SizedBox(height: 20),

        _seccionProductos(),

        const SizedBox(height: 16),

        _tarjetaTotales(),

        const SizedBox(height: 20),

        FilledButton.icon(
          onPressed: _puedeEmitir ? _emitir : null,
          icon: _emitiendo
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.send),
          label: Text(
            _emitiendo ? 'Emitiendo...' : 'Emitir factura',
          ),
        ),

        if (_tipo == '31' &&
            (_cliente == null || _cliente!.rnc.isEmpty))
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Para emitir una factura de crédito fiscal necesitas '
              'seleccionar un cliente con RNC.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
