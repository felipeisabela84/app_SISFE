/// Modelos de noticias, videos y foro (ver docs/openapi.yaml).
String _texto(dynamic v) => v?.toString() ?? '';

String? _textoOpcional(dynamic v) {
  final t = v?.toString();
  return (t == null || t.isEmpty) ? null : t;
}

int _entero(dynamic v) =>
    v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? 0;

class Noticia {
  final int id;
  final String titulo;
  final String descripcion;
  final String? imagen;
  final String fecha;
  final String url;

  /// Solo viene en el detalle (`GET /noticias/{id}`).
  final String contenido;

  const Noticia({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.imagen,
    required this.fecha,
    required this.url,
    this.contenido = '',
  });

  factory Noticia.fromJson(Map<String, dynamic> json) => Noticia(
    id: _entero(json['id']),
    titulo: _texto(json['titulo']),
    descripcion: _texto(json['descripcion']),
    imagen: _textoOpcional(json['imagen']),
    fecha: _texto(json['fecha']),
    url: _texto(json['url']),
    contenido: _texto(json['contenido']),
  );
}

class Video {
  final String id;
  final String nombre;
  final String url;
  final String miniatura;

  const Video({
    required this.id,
    required this.nombre,
    required this.url,
    required this.miniatura,
  });

  factory Video.fromJson(Map<String, dynamic> json) {
    final codigo = _texto(json['codigo_youtube']);
    return Video(
      id: _texto(json['id']),
      nombre: _texto(json['nombre']),
      url:
          _textoOpcional(json['url']) ??
          (codigo.isEmpty ? '' : 'https://www.youtube.com/watch?v=$codigo'),
      miniatura:
          _textoOpcional(json['miniatura']) ??
          (codigo.isEmpty
              ? ''
              : 'https://img.youtube.com/vi/$codigo/hqdefault.jpg'),
    );
  }
}

class Respuesta {
  final String id;
  final String contenido;
  final String autor;
  final String? autorFotoUrl;
  final String creado;

  const Respuesta({
    required this.id,
    required this.contenido,
    required this.autor,
    required this.autorFotoUrl,
    required this.creado,
  });

  factory Respuesta.fromJson(Map<String, dynamic> json) => Respuesta(
    id: _texto(json['id']),
    contenido: _texto(json['contenido']),
    autor: _texto(json['autor']),
    autorFotoUrl: _textoOpcional(json['autor_foto_url']),
    creado: _texto(json['creado']),
  );
}

class Pregunta {
  final String id;
  final String titulo;
  final String contenido;
  final String autor;
  final String? autorFotoUrl;
  final String matricula;
  final int totalRespuestas;
  final String creado;

  /// Solo viene en el detalle (`GET /foro/preguntas/{id}`).
  final List<Respuesta> respuestas;

  const Pregunta({
    required this.id,
    required this.titulo,
    required this.contenido,
    required this.autor,
    required this.autorFotoUrl,
    required this.matricula,
    required this.totalRespuestas,
    required this.creado,
    this.respuestas = const [],
  });

  factory Pregunta.fromJson(Map<String, dynamic> json) {
    final crudas = json['respuestas'];
    final respuestas = crudas is List
        ? crudas
              .whereType<Map>()
              .map((r) => Respuesta.fromJson(Map<String, dynamic>.from(r)))
              .toList()
        : <Respuesta>[];
    return Pregunta(
      id: _texto(json['id']),
      titulo: _texto(json['titulo']),
      contenido: _texto(json['contenido']),
      autor: _texto(json['autor']),
      autorFotoUrl: _textoOpcional(json['autor_foto_url']),
      matricula: _texto(json['matricula']),
      // En la lista viene `total_respuestas`; en el detalle, la lista completa.
      totalRespuestas: json.containsKey('total_respuestas')
          ? _entero(json['total_respuestas'])
          : respuestas.length,
      creado: _texto(json['creado']),
      respuestas: respuestas,
    );
  }
}
