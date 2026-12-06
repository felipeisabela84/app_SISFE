import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import 'factura_detalle_screen.dart';

class FacturasScreen extends StatefulWidget {
  const FacturasScreen({super.key});

  @override
  State<FacturasScreen> createState() => _FacturasScreenState();
}

class _FacturasScreenState extends State<FacturasScreen> {
  List<Map<String, dynamic>> _facturas = [];

  bool _cargando = true;
  bool _cargandoMas = false;
  String? _error;
  String? _pdfCargandoId;

  int _total = 0;
  int _paginaActual = 1;
  final int _porPagina = 50;

  String _busqueda = '';
  String _filtroEstado = 'todos';

  @override
  void initState() {
    super.initState();
    _cargarFacturas();
  }

  Future<void> _cargarFacturas({bool siguiente = false}) async {
    if (siguiente) {
      if (_cargandoMas || _facturas.length >= _total) return;

      setState(() => _cargandoMas = true);
    } else {
      setState(() {
        _cargando = true;
        _error = null;
        _paginaActual = 1;
      });
    }

    final pagina = siguiente ? _paginaActual + 1 : 1;

    try {
      final respuesta = await ApiClient.get(
        '/facturas?pagina=$pagina&por_pagina=$_porPagina',
      );

      final lista = respuesta['facturas'];

      if (lista is! List) {
        throw ApiException(
          'La API no devolvió una lista de facturas.',
        );
      }

      final nuevas = lista
          .whereType<Map>()
          .map((f) => Map<String, dynamic>.from(f))
          .toList();

      if (!mounted) return;

      setState(() {
        if (siguiente) {
          _facturas.addAll(nuevas);
        } else {
          _facturas = nuevas;
        }

        _paginaActual = pagina;
        _total = (respuesta['total'] as num?)?.toInt() ??
            _facturas.length;

        _cargando = false;
        _cargandoMas = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e is ApiException
            ? e.mensaje
            : 'No se pudieron cargar las facturas.';

        _cargando = false;
        _cargandoMas = false;
      });
    }
  }

  String _texto(dynamic valor, [String defecto = '-']) {
    if (valor == null || valor.toString().isEmpty) {
      return defecto;
    }
    return valor.toString();
  }

  String _fecha(dynamic valor) {
    if (valor == null) return '-';

    final fecha = DateTime.tryParse(valor.toString());
    if (fecha == null) return valor.toString();

    return '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/'
        '${fecha.year}';
  }

  Color _colorEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'aceptado':
      case 'aceptado_obs':
        return Colors.green;
      case 'rechazado':
        return Colors.red;
      case 'enviado':
      case 'pendiente':
        return Colors.orange;
      default:
        return Colors.blueGrey;
    }
  }

  IconData _iconoEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'aceptado':
      case 'aceptado_obs':
        return Icons.check_circle;
      case 'rechazado':
        return Icons.cancel;
      case 'enviado':
      case 'pendiente':
        return Icons.hourglass_top;
      default:
        return Icons.receipt_long;
    }
  }

  Widget _estado(String estado) {
    final color = _colorEstado(estado);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_iconoEstado(estado), color: color, size: 18),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            estado.replaceAll('_', ' '),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> get _facturasFiltradas {
    return _facturas.where((factura) {
      final receptor = factura['receptor'] is Map
          ? Map<String, dynamic>.from(factura['receptor'])
          : <String, dynamic>{};

      final ncf = _texto(factura['ncf'], '').toLowerCase();
      final nombre = _texto(
        receptor['razon_social'],
        '',
      ).toLowerCase();

      final coincideBusqueda = ncf.contains(_busqueda) ||
          nombre.contains(_busqueda);

      final estado = _texto(
        factura['estado_dgii'],
        '',
      ).toLowerCase();

      bool coincideEstado;

      switch (_filtroEstado) {
        case 'aceptado':
          coincideEstado = estado == 'aceptado' ||
              estado == 'aceptado_obs';
          break;
        case 'rechazado':
          coincideEstado = estado == 'rechazado';
          break;
        case 'pendiente':
          coincideEstado = estado == 'enviado' ||
              estado == 'pendiente';
          break;
        default:
          coincideEstado = true;
      }

      return coincideBusqueda && coincideEstado;
    }).toList();
  }

  Future<void> _abrirPdf(
    Map<String, dynamic> factura,
  ) async {
    final id = factura['id']?.toString();

    if (id == null || id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se encontró el identificador de la factura.',
          ),
        ),
      );
      return;
    }

    if (_pdfCargandoId != null) return;

    setState(() => _pdfCargandoId = id);

    try {
      final bytes = await ApiClient.descargarPdf(
        '/facturas/$id/pdf',
      );

      final directorio = await getTemporaryDirectory();

      final ncf = (factura['ncf'] ?? id)
          .toString()
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

      final archivo = File(
        '${directorio.path}/factura_$ncf.pdf',
      );

      await archivo.writeAsBytes(bytes, flush: true);

      if (!mounted) return;

      final resultado = await OpenFilex.open(
        archivo.path,
        type: 'application/pdf',
      );

      if (!mounted) return;

      if (resultado.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo abrir el PDF: ${resultado.message}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      final mensaje = e is ApiException
          ? e.mensaje
          : 'No se pudo descargar el PDF. Intenta nuevamente.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mensaje)),
      );
    } finally {
      if (mounted) {
        setState(() => _pdfCargandoId = null);
      }
    }
  }

  void _mostrarDetalle(Map<String, dynamic> factura) {
    final receptor = factura['receptor'] is Map
        ? Map<String, dynamic>.from(factura['receptor'])
        : <String, dynamic>{};

    final subtotal =
        (factura['subtotal'] as num?)?.toDouble() ?? 0;

    final itbis =
        (factura['total_itbis'] as num?)?.toDouble() ?? 0;

    final total =
        (factura['total'] as num?)?.toDouble() ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Detalle de factura',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),

                _detalle('NCF', _texto(factura['ncf'])),
                _detalle('Tipo', _texto(factura['tipo_nombre'])),
                _detalle('Fecha', _fecha(factura['fecha_emision'])),
                _detalle(
                  'Receptor',
                  _texto(receptor['razon_social'], 'Consumidor final'),
                ),
                _detalle('RNC receptor', _texto(receptor['rnc'])),

                const Divider(),

                _detalle('Subtotal', dinero(subtotal)),
                _detalle('ITBIS', dinero(itbis)),
                _detalle('Total', dinero(total)),

                const Divider(),

                _detalle(
                  'Estado DGII',
                  _texto(factura['estado_dgii']),
                ),
                _detalle(
                  'Saldo',
                  dinero(
                    (factura['saldo'] as num?)?.toDouble() ?? total,
                  ),
                ),
                _detalle(
                  'Anulada',
                  factura['anulada'] == true ? 'Sí' : 'No',
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _pdfCargandoId ==
                            factura['id']?.toString()
                        ? null
                        : () => _abrirPdf(factura),
                    icon: _pdfCargandoId ==
                            factura['id']?.toString()
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(
                      _pdfCargandoId ==
                              factura['id']?.toString()
                          ? 'Descargando PDF...'
                          : 'Ver PDF',
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.of(this.context).push(
                        MaterialPageRoute(
                          builder: (_) => FacturaDetalleScreen(
                            facturaId: factura['id']?.toString() ?? '',
                            ncf: _texto(factura['ncf'], ''),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.list_alt),
                    label: const Text('Items, compartir y adjuntos'),
                  ),
                ),

                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detalle(String titulo, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              titulo,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaFactura(Map<String, dynamic> factura) {
    final receptor = factura['receptor'] is Map
        ? Map<String, dynamic>.from(factura['receptor'])
        : <String, dynamic>{};

    final estado = _texto(
      factura['estado_dgii'],
      'desconocido',
    );

    final total =
        (factura['total'] as num?)?.toDouble() ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _mostrarDetalle(factura),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _texto(factura['ncf']),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),

              const SizedBox(height: 10),

              Text(
                _texto(
                  receptor['razon_social'],
                  'Consumidor final',
                ),
              ),

              const SizedBox(height: 5),

              Text(
                'Fecha: ${_fecha(factura['fecha_emision'])}',
                style: const TextStyle(color: Colors.grey),
              ),

              const Divider(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _estado(estado),
                  Text(
                    dinero(total),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buscador() {
    return TextField(
      decoration: InputDecoration(
        hintText: 'Buscar por NCF o receptor...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _busqueda.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  setState(() => _busqueda = '');
                },
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onChanged: (valor) {
        setState(() {
          _busqueda = valor.trim().toLowerCase();
        });
      },
    );
  }

  Widget _filtros() {
    return DropdownButtonFormField<String>(
      initialValue: _filtroEstado,
      decoration: InputDecoration(
        labelText: 'Filtrar por estado',
        prefixIcon: const Icon(Icons.filter_list),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      items: const [
        DropdownMenuItem(
          value: 'todos',
          child: Text('Todas las facturas'),
        ),
        DropdownMenuItem(
          value: 'aceptado',
          child: Text('Aceptadas'),
        ),
        DropdownMenuItem(
          value: 'rechazado',
          child: Text('Rechazadas'),
        ),
        DropdownMenuItem(
          value: 'pendiente',
          child: Text('Pendientes'),
        ),
      ],
      onChanged: (valor) {
        if (valor != null) {
          setState(() => _filtroEstado = valor);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final facturasVisibles = _facturasFiltradas;

    return RefreshIndicator(
      onRefresh: _cargarFacturas,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mis facturas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${facturasVisibles.length} de $_total facturas',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Actualizar',
                onPressed: _cargando ? null : _cargarFacturas,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _buscador(),

          const SizedBox(height: 12),

          _filtros(),

          const SizedBox(height: 16),

          if (_cargando)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null && _facturas.isEmpty)
            Column(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _cargarFacturas,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            )
          else if (facturasVisibles.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off,
                    size: 56,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No se encontraron facturas con esos criterios.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            for (final factura in facturasVisibles)
              _tarjetaFactura(factura),

          if (_error != null && _facturas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),

          if (!_cargando &&
              _facturas.length < _total)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _cargandoMas
                      ? null
                      : () => _cargarFacturas(siguiente: true),
                  icon: _cargandoMas
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(
                    _cargandoMas
                        ? 'Cargando...'
                        : 'Cargar más facturas',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
