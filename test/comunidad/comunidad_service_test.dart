import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/comunidad/comunidad_service.dart';
import 'package:app_sisfe/features/comunidad/formato.dart';
import 'package:app_sisfe/features/comunidad/publicacion_model.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _fixture(String nombre) =>
    File('test/comunidad/$nombre').readAsStringSync();

http.Response _json(String cuerpo, [int estado = 200]) => http.Response(
  cuerpo,
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('modelos (respuestas reales de la API)', () {
    test('Noticia: lista y detalle', () {
      final lista = jsonDecode(_fixture('noticias.json')) as Map;
      final n = Noticia.fromJson(
        Map<String, dynamic>.from((lista['noticias'] as List).first as Map),
      );
      expect(n.id, 1530365);
      expect(n.titulo, 'Nuevos plazos para facturación electrónica');
      expect(n.imagen, startsWith('https://'));
      expect(n.contenido, isEmpty); // la lista no trae el contenido

      final detalle = jsonDecode(_fixture('noticia_detalle.json')) as Map;
      final d = Noticia.fromJson(Map<String, dynamic>.from(detalle['noticia']));
      expect(d.contenido, isNotEmpty);
    });

    test('Noticia sin imagen deja imagen en null', () {
      final n = Noticia.fromJson({'id': 1, 'titulo': 'x', 'imagen': ''});
      expect(n.imagen, isNull);
    });

    test('Video: usa miniatura y url de la API', () {
      final j = jsonDecode(_fixture('videos.json')) as Map;
      final v = Video.fromJson(
        Map<String, dynamic>.from((j['videos'] as List).first as Map),
      );
      expect(v.nombre, '¿Qué es la Facturación Electrónica?');
      expect(v.url, 'https://www.youtube.com/watch?v=oPc71x6FSCE');
      expect(v.miniatura, contains('img.youtube.com'));
    });

    test('Video: si faltan url y miniatura los arma con el código', () {
      final v = Video.fromJson({'id': '1', 'codigo_youtube': 'abc123'});
      expect(v.url, 'https://www.youtube.com/watch?v=abc123');
      expect(v.miniatura, 'https://img.youtube.com/vi/abc123/hqdefault.jpg');
    });

    test('Pregunta: en la lista usa total_respuestas', () {
      final j = jsonDecode(_fixture('foro.json')) as Map;
      final p = Pregunta.fromJson(
        Map<String, dynamic>.from((j['preguntas'] as List).first as Map),
      );
      expect(p.totalRespuestas, 2);
      expect(p.respuestas, isEmpty);
      expect(p.autorFotoUrl, isNull);
    });

    test('Pregunta: en el detalle trae las respuestas', () {
      final j = jsonDecode(_fixture('pregunta.json')) as Map;
      final p = Pregunta.fromJson(Map<String, dynamic>.from(j['pregunta']));
      expect(p.respuestas, hasLength(2));
      expect(p.totalRespuestas, 2);
      expect(p.respuestas.first.contenido, 'Respondi yo mismo');
    });
  });

  group('formato', () {
    test('fechaCorta y fechaHora', () {
      expect(fechaCorta('2026-11-30T13:05:31'), '30 nov 2026');
      expect(fechaCorta('no es fecha'), '');
      expect(fechaHora('2026-11-30T13:05:31'), '30 nov 2026, 1:05 p. m.');
      expect(fechaHora('2026-11-30T00:07:00'), '30 nov 2026, 12:07 a. m.');
    });

    test('inicial', () {
      expect(inicial('  ana'), 'A');
      expect(inicial(''), '?');
    });
  });

  group('ComunidadService envía lo que la API espera', () {
    test('noticias pide página y tamaño', () async {
      late Uri visto;
      await http.runWithClient(
        () async {
          final r = await ComunidadService.noticias(pagina: 2);
          expect(r.total, 50);
          expect(r.noticias, hasLength(2));
        },
        () => MockClient((req) async {
          visto = req.url;
          return _json(_fixture('noticias.json'));
        }),
      );
      expect(visto.path, endsWith('/noticias'));
      expect(visto.queryParameters, {'pagina': '2', 'por_pagina': '10'});
    });

    test(
      'preguntas: buscar y alcance=matricula solo cuando se piden',
      () async {
        final vistos = <Uri>[];
        await http.runWithClient(
          () async {
            await ComunidadService.preguntas();
            await ComunidadService.preguntas(buscar: ' e-CF ', soloMiApp: true);
          },
          () => MockClient((req) async {
            vistos.add(req.url);
            return _json(_fixture('foro.json'));
          }),
        );
        expect(vistos[0].queryParameters, {'pagina': '1'});
        expect(vistos[1].queryParameters, {
          'buscar': 'e-CF',
          'alcance': 'matricula',
          'pagina': '1',
        });
      },
    );

    test(
      'crearPregunta y responder hacen POST con el cuerpo correcto',
      () async {
        final llamadas = <http.Request>[];
        await http.runWithClient(
          () async {
            final p = await ComunidadService.crearPregunta(
              '  Hola mundo ',
              ' ¿Cómo? ',
            );
            expect(p.id, 'nueva');
            await ComunidadService.responder('abc', ' Así ');
          },
          () => MockClient((req) async {
            llamadas.add(req);
            return _json(
              jsonEncode({
                'ok': true,
                'pregunta': {'id': 'nueva', 'titulo': 'Hola mundo'},
              }),
              201,
            );
          }),
        );
        expect(llamadas[0].method, 'POST');
        expect(llamadas[0].url.path, endsWith('/foro/preguntas'));
        expect(jsonDecode(llamadas[0].body), {
          'titulo': 'Hola mundo',
          'contenido': '¿Cómo?',
        });
        expect(
          llamadas[1].url.path,
          endsWith('/foro/preguntas/abc/respuestas'),
        );
        expect(jsonDecode(llamadas[1].body), {'contenido': 'Así'});
      },
    );

    test('un error de la API llega como ApiException con su mensaje', () async {
      await http.runWithClient(
        () async {
          expect(
            ComunidadService.videos(),
            throwsA(predicate((e) => e.toString() == 'Servicio no disponible')),
          );
        },
        () => MockClient(
          (_) async => _json(
            jsonEncode({'ok': false, 'error': 'Servicio no disponible'}),
            503,
          ),
        ),
      );
    });
  });
}
