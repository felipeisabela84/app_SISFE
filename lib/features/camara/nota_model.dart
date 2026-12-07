/// Una nota guardada en el teléfono, con una foto opcional.
class Nota {
  final String id;
  final String titulo;
  final String texto;

  /// Ruta de la foto dentro del almacenamiento de la app (o `null`).
  final String? rutaFoto;

  /// Fecha de creación en formato ISO 8601.
  final String fecha;

  const Nota({
    required this.id,
    required this.titulo,
    required this.texto,
    required this.rutaFoto,
    required this.fecha,
  });

  Nota copyWith({String? titulo, String? texto, String? rutaFoto}) => Nota(
    id: id,
    titulo: titulo ?? this.titulo,
    texto: texto ?? this.texto,
    rutaFoto: rutaFoto ?? this.rutaFoto,
    fecha: fecha,
  );

  /// Igual que [copyWith] pero permite quitar la foto.
  Nota sinFoto() =>
      Nota(id: id, titulo: titulo, texto: texto, rutaFoto: null, fecha: fecha);

  Map<String, dynamic> toJson() => {
    'id': id,
    'titulo': titulo,
    'texto': texto,
    'rutaFoto': rutaFoto,
    'fecha': fecha,
  };

  factory Nota.fromJson(Map<String, dynamic> json) => Nota(
    id: json['id']?.toString() ?? '',
    titulo: json['titulo']?.toString() ?? '',
    texto: json['texto']?.toString() ?? '',
    rutaFoto: (json['rutaFoto']?.toString().isEmpty ?? true)
        ? null
        : json['rutaFoto'].toString(),
    fecha: json['fecha']?.toString() ?? '',
  );
}
