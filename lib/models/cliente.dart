String _t(dynamic v) => v?.toString() ?? '';

class Cliente {
  final String id;
  final String rnc;
  final String nombre;
  final String nombreComercial;
  final String telefono;
  final String correo;
  final String direccion;
  final String municipio;
  final String provincia;
  final double? latitud;
  final double? longitud;
  final String notas;

  Cliente({
    required this.id,
    required this.rnc,
    required this.nombre,
    required this.nombreComercial,
    required this.telefono,
    required this.correo,
    required this.direccion,
    required this.municipio,
    required this.provincia,
    this.latitud,
    this.longitud,
    required this.notas,
  });

  factory Cliente.fromJson(Map<String, dynamic> j) => Cliente(
        id: _t(j['id']),
        rnc: _t(j['rnc']),
        nombre: _t(j['nombre']),
        nombreComercial: _t(j['nombre_comercial']),
        telefono: _t(j['telefono']),
        correo: _t(j['correo']),
        direccion: _t(j['direccion']),
        municipio: _t(j['municipio']),
        provincia: _t(j['provincia']),
        latitud: (j['latitud'] as num?)?.toDouble(),
        longitud: (j['longitud'] as num?)?.toDouble(),
        notas: _t(j['notas']),
      );
}