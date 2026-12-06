/// Modelos de la respuesta de `GET /estadisticas` (ver docs/openapi.yaml).
double _numero(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

int _entero(dynamic v) => _numero(v).round();

List<Map<String, dynamic>> _lista(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

/// Un punto de una serie temporal (día `2026-12-05` o mes `2026-12`).
class PuntoSerie {
  final String periodo;
  final int cantidad;
  final double total;
  final double itbis;

  const PuntoSerie({
    required this.periodo,
    required this.cantidad,
    required this.total,
    required this.itbis,
  });

  factory PuntoSerie.fromJson(Map<String, dynamic> json) => PuntoSerie(
    periodo: json['periodo']?.toString() ?? '',
    cantidad: _entero(json['cantidad']),
    total: _numero(json['total']),
    itbis: _numero(json['itbis']),
  );
}

/// Facturación agrupada por tipo de e-CF (31, 32, 44…).
class TotalPorTipo {
  final String tipoEcf;
  final String nombre;
  final int cantidad;
  final double total;

  const TotalPorTipo({
    required this.tipoEcf,
    required this.nombre,
    required this.cantidad,
    required this.total,
  });

  factory TotalPorTipo.fromJson(Map<String, dynamic> json) => TotalPorTipo(
    tipoEcf: json['tipo_ecf']?.toString() ?? '',
    nombre: json['nombre']?.toString() ?? '',
    cantidad: _entero(json['cantidad']),
    total: _numero(json['total']),
  );
}

class ProductoTop {
  final String descripcion;
  final double cantidad;
  final double total;

  const ProductoTop({
    required this.descripcion,
    required this.cantidad,
    required this.total,
  });

  factory ProductoTop.fromJson(Map<String, dynamic> json) => ProductoTop(
    descripcion: json['descripcion']?.toString() ?? '',
    cantidad: _numero(json['cantidad']),
    total: _numero(json['total']),
  );
}

/// Totales del usuario. Ojo: la API **excluye las rechazadas** de estos números.
class ResumenFacturacion {
  final int facturas;
  final double total;
  final double itbis;
  final double promedio;
  final int clientes;
  final int productos;

  const ResumenFacturacion({
    required this.facturas,
    required this.total,
    required this.itbis,
    required this.promedio,
    required this.clientes,
    required this.productos,
  });

  factory ResumenFacturacion.fromJson(Map<String, dynamic> json) =>
      ResumenFacturacion(
        facturas: _entero(json['facturas']),
        total: _numero(json['total']),
        itbis: _numero(json['itbis']),
        promedio: _numero(json['promedio']),
        clientes: _entero(json['clientes']),
        productos: _entero(json['productos']),
      );
}

class Estadisticas {
  final ResumenFacturacion resumen;
  final Map<String, int> porEstado;
  final List<PuntoSerie> porDia;
  final List<PuntoSerie> porMes;
  final List<TotalPorTipo> porTipo;
  final List<ProductoTop> topProductos;

  const Estadisticas({
    required this.resumen,
    required this.porEstado,
    required this.porDia,
    required this.porMes,
    required this.porTipo,
    required this.topProductos,
  });

  /// Aceptadas = `aceptado` + `aceptado_obs` (aceptada con observaciones).
  int get aceptadas =>
      (porEstado['aceptado'] ?? 0) + (porEstado['aceptado_obs'] ?? 0);

  /// Pendientes = enviadas a la DGII que aún no tienen estado final.
  int get pendientes => porEstado['enviado'] ?? 0;

  int get rechazadas => porEstado['rechazado'] ?? 0;

  /// Todas las facturas, rechazadas incluidas (`resumen.facturas` no las cuenta).
  int get totalFacturas => aceptadas + pendientes + rechazadas;

  factory Estadisticas.fromJson(Map<String, dynamic> json) {
    final estados = <String, int>{};
    final crudo = json['por_estado'];
    if (crudo is Map) {
      crudo.forEach((k, v) => estados[k.toString()] = _entero(v));
    }
    return Estadisticas(
      resumen: ResumenFacturacion.fromJson(
        json['resumen'] is Map
            ? Map<String, dynamic>.from(json['resumen'] as Map)
            : <String, dynamic>{},
      ),
      porEstado: estados,
      porDia: _lista(json['por_dia']).map(PuntoSerie.fromJson).toList(),
      porMes: _lista(json['por_mes']).map(PuntoSerie.fromJson).toList(),
      porTipo: _lista(json['por_tipo']).map(TotalPorTipo.fromJson).toList(),
      topProductos: _lista(json['top_productos'])
          .map(ProductoTop.fromJson)
          .toList(),
    );
  }
}
