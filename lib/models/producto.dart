String _t(dynamic v) => v?.toString() ?? '';

class Producto {
  final String id;
  final String codigo;
  final String nombre;
  final String descripcion;
  final String categoria;
  final double precio;
  final double tasaItbis;
  final double precioConItbis;
  final int unidadMedida;
  final String unidadNombre;
  final int bienServicio; // 1 = producto, 2 = servicio
  final String tipo;
  final String? imagenUrl;
  final bool activo;

  Producto({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.descripcion,
    required this.categoria,
    required this.precio,
    required this.tasaItbis,
    required this.precioConItbis,
    required this.unidadMedida,
    required this.unidadNombre,
    required this.bienServicio,
    required this.tipo,
    this.imagenUrl,
    required this.activo,
  });

  factory Producto.fromJson(Map<String, dynamic> j) => Producto(
        id: _t(j['id']),
        codigo: _t(j['codigo']),
        nombre: _t(j['nombre']),
        descripcion: _t(j['descripcion']),
        categoria: _t(j['categoria']),
        precio: (j['precio'] as num?)?.toDouble() ?? 0,
        tasaItbis: (j['tasa_itbis'] as num?)?.toDouble() ?? 0,
        precioConItbis: (j['precio_con_itbis'] as num?)?.toDouble() ?? 0,
        unidadMedida: (j['unidad_medida'] as num?)?.toInt() ?? 0,
        unidadNombre: _t(j['unidad_nombre']),
        bienServicio: (j['bien_servicio'] as num?)?.toInt() ?? 1,
        tipo: _t(j['tipo']),
        imagenUrl: j['imagen_url']?.toString(),
        activo: j['activo'] == true,
      );
}