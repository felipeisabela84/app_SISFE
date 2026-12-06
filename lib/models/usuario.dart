class Usuario {
  final String nombre;
  final String apellido;
  final String correo;
  final String matricula;
  final String? fotoUrl;
  final bool empresaConfigurada;

  Usuario({
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.matricula,
    this.fotoUrl,
    this.empresaConfigurada = true,
  });

  String get nombreCompleto => '$nombre $apellido'.trim();

  factory Usuario.fromJson(Map<String, dynamic> json) {
    final u = json['usuario'] is Map
        ? json['usuario'] as Map<String, dynamic>
        : json;
    return Usuario(
      nombre: u['nombre']?.toString() ?? '',
      apellido: u['apellido']?.toString() ?? '',
      correo: u['correo']?.toString() ?? '',
      matricula: u['matricula']?.toString() ?? '',
      fotoUrl: (u['foto_url']?.toString().isEmpty ?? true)
          ? null
          : u['foto_url'].toString(),
      empresaConfigurada: u['empresa_configurada'] != false,
    );
  }
}