class Usuario {
  final String nombre;
  final String apellido;
  final String correo;
  final String matricula;

  Usuario({
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.matricula,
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
    );
  }
}