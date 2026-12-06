import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../comunidad/widgets/piezas.dart';
import 'factura_detalle_screen.dart';

class _Punto {
  final String id;
  final String ncf;
  final String estado;
  final double total;
  final LatLng posicion;

  const _Punto(this.id, this.ncf, this.estado, this.total, this.posicion);
}

/// Mapa con un marcador por factura emitida, según la ubicación GPS con la
/// que se creó (`GET /facturas` → `ubicacion`). Usa OpenStreetMap.
class MapaFacturasScreen extends StatefulWidget {
  const MapaFacturasScreen({super.key});

  @override
  State<MapaFacturasScreen> createState() => _MapaFacturasScreenState();
}

class _MapaFacturasScreenState extends State<MapaFacturasScreen> {
  List<_Punto> _puntos = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final data = await ApiClient.get('/facturas?pagina=1&por_pagina=100');
      final lista = data['facturas'] as List? ?? [];
      final puntos = <_Punto>[];
      for (final f in lista.whereType<Map>()) {
        final u = f['ubicacion'];
        if (u is! Map) continue;
        final lat = (u['latitud'] as num?)?.toDouble();
        final lon = (u['longitud'] as num?)?.toDouble();
        if (lat == null || lon == null) continue;
        puntos.add(
          _Punto(
            f['id']?.toString() ?? '',
            f['ncf']?.toString() ?? '',
            f['estado_dgii']?.toString() ?? '',
            (f['total'] as num?)?.toDouble() ?? 0,
            LatLng(lat, lon),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _puntos = puntos;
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

  void _abrir(_Punto p) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FacturaDetalleScreen(facturaId: p.id, ncf: p.ncf),
      ),
    );
  }

  void _mostrarResumen(_Punto p) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListTile(
          leading: Icon(Icons.location_on, color: colorEstadoFactura(p.estado)),
          title: Text(p.ncf),
          subtitle: Text('${nombreEstadoFactura(p.estado)}  ·  ${dinero(p.total)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.pop(ctx);
            _abrir(p);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null) {
      return ErrorReintentar(mensaje: _error!, onReintentar: _cargar);
    }
    if (_puntos.isEmpty) {
      return const EstadoVacio(
        icono: Icons.location_off,
        mensaje: 'Aún no hay facturas con ubicación para mostrar en el mapa.',
      );
    }
    final bounds = LatLngBounds.fromPoints(_puntos.map((p) => p.posicion).toList());
    return FlutterMap(
      options: MapOptions(
        initialCameraFit: _puntos.length == 1
            ? null
            : CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
        initialCenter: _puntos.first.posicion,
        initialZoom: 14,
        maxZoom: 18,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.app_sisfe',
        ),
        MarkerLayer(
          markers: [
            for (final p in _puntos)
              Marker(
                point: p.posicion,
                width: 44,
                height: 44,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => _mostrarResumen(p),
                  child: Tooltip(
                    message: p.ncf,
                    child: Icon(
                      Icons.location_on,
                      size: 44,
                      color: colorEstadoFactura(p.estado),
                    ),
                  ),
                ),
              ),
          ],
        ),
        SimpleAttributionLayer(
          builder: (_) => const Text('© OpenStreetMap contributors'),
        ),
      ],
    );
  }
}
