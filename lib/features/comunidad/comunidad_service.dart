import '../../core/api_client.dart';
import 'publicacion_model.dart';

/// Llamadas de noticias, videos y foro. Todo pasa por [ApiClient].
class ComunidadService {
  static const noticiasPorPagina = 10;

  static List<Map<String, dynamic>> _lista(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];

  static Map<String, dynamic> _mapa(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static String _consulta(Map<String, String> params) =>
      params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';

  // ── Noticias ──────────────────────────────────────────────────────────
  static Future<({List<Noticia> noticias, int total})> noticias({
    int pagina = 1,
  }) async {
    final data = await ApiClient.get(
      '/noticias${_consulta({'pagina': '$pagina', 'por_pagina': '$noticiasPorPagina'})}',
    );
    final total = data['total'];
    return (
      noticias: _lista(data['noticias']).map(Noticia.fromJson).toList(),
      total: total is num ? total.toInt() : 0,
    );
  }

  static Future<Noticia> noticia(int id) async {
    final data = await ApiClient.get('/noticias/$id');
    return Noticia.fromJson(_mapa(data['noticia']));
  }

  // ── Videos ────────────────────────────────────────────────────────────
  static Future<List<Video>> videos() async {
    final data = await ApiClient.get('/videos');
    return _lista(data['videos']).map(Video.fromJson).toList();
  }

  // ── Foro ──────────────────────────────────────────────────────────────
  /// [soloMiApp] filtra las preguntas hechas desde la app de este equipo.
  static Future<({List<Pregunta> preguntas, int total})> preguntas({
    String buscar = '',
    bool soloMiApp = false,
    int pagina = 1,
  }) async {
    final data = await ApiClient.get(
      '/foro/preguntas${_consulta({if (buscar.trim().isNotEmpty) 'buscar': buscar.trim(), if (soloMiApp) 'alcance': 'matricula', 'pagina': '$pagina'})}',
    );
    final preguntas = _lista(data['preguntas']).map(Pregunta.fromJson).toList();
    final total = data['total'];
    return (
      preguntas: preguntas,
      total: total is num ? total.toInt() : preguntas.length,
    );
  }

  static Future<Pregunta> pregunta(String id) async {
    final data = await ApiClient.get('/foro/preguntas/$id');
    return Pregunta.fromJson(_mapa(data['pregunta']));
  }

  static Future<Pregunta> crearPregunta(String titulo, String contenido) async {
    final data = await ApiClient.post('/foro/preguntas', {
      'titulo': titulo.trim(),
      'contenido': contenido.trim(),
    });
    return Pregunta.fromJson(_mapa(data['pregunta']));
  }

  static Future<void> responder(String preguntaId, String contenido) async {
    await ApiClient.post('/foro/preguntas/$preguntaId/respuestas', {
      'contenido': contenido.trim(),
    });
  }
}
