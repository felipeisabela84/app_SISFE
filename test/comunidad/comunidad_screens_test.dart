import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/comunidad/comunidad_screen.dart';
import 'package:app_sisfe/features/comunidad/foro_screen.dart';
import 'package:app_sisfe/features/comunidad/noticias_screen.dart';
import 'package:app_sisfe/features/comunidad/pregunta_screen.dart';
import 'package:app_sisfe/features/comunidad/videos_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

String _fixture(String nombre) =>
    File('test/comunidad/$nombre').readAsStringSync();

Map<String, dynamic> _leer(String nombre) =>
    jsonDecode(_fixture(nombre)) as Map<String, dynamic>;

http.Response _json(Object cuerpo, [int estado = 200]) => http.Response(
  cuerpo is String ? cuerpo : jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Simula la API; cada petición queda en [log] para poder inspeccionarla.
http.Client _cliente(List<http.Request> log, {bool falla = false}) {
  return MockClient((req) async {
    log.add(req);
    if (falla) return _json({'ok': false, 'error': 'Sin conexión'}, 503);
    final ruta = req.url.path;
    if (req.method == 'POST' && ruta.endsWith('/foro/preguntas')) {
      return _json({
        'ok': true,
        'pregunta': _leer('pregunta.json')['pregunta'],
      }, 201);
    }
    if (req.method == 'POST' && ruta.endsWith('/respuestas')) {
      return _json({'ok': true}, 201);
    }
    if (ruta.endsWith('/videos')) return _json(_fixture('videos.json'));
    if (RegExp(r'/noticias/\d+$').hasMatch(ruta)) {
      return _json(_fixture('noticia_detalle.json'));
    }
    if (ruta.endsWith('/noticias')) return _json(_fixture('noticias.json'));
    if (RegExp(r'/foro/preguntas/[^/]+$').hasMatch(ruta)) {
      return _json(_fixture('pregunta.json'));
    }
    if (ruta.endsWith('/foro/preguntas')) return _json(_fixture('foro.json'));
    return _json({'ok': false, 'error': 'Ruta no simulada: $ruta'}, 404);
  });
}

Future<void> _montar(
  WidgetTester tester,
  Widget pantalla, {
  Size tamano = const Size(360, 800),
  double escalaTexto = 1.0,
  Brightness brillo = Brightness.light,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: tamano,
        textScaler: TextScaler.linear(escalaTexto),
      ),
      child: MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.indigo,
          brightness: brillo,
        ),
        home: Scaffold(body: pantalla),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final tituloNoticia =
      (_leer('noticias.json')['noticias'] as List).first['titulo'] as String;
  final nombreVideo =
      (_leer('videos.json')['videos'] as List).first['nombre'] as String;
  final tituloPregunta =
      (_leer('foro.json')['preguntas'] as List).first['titulo'] as String;

  final pantallas = <String, Widget Function()>{
    'Noticias': () => const NoticiasScreen(),
    'Videos': () => const VideosScreen(),
    'Foro': () => const ForoScreen(),
    'Comunidad': () => const ComunidadScreen(),
  };
  final tamanos = {
    '320x568': const Size(320, 568),
    '360x800': const Size(360, 800),
    '900x1200': const Size(900, 1200),
  };

  for (final p in pantallas.entries) {
    for (final t in tamanos.entries) {
      for (final escala in [1.0, 2.0]) {
        testWidgets('${p.key}: sin desbordes en ${t.key}, texto x$escala', (
          tester,
        ) async {
          await http.runWithClient(() async {
            await _montar(
              tester,
              p.value(),
              tamano: t.value,
              escalaTexto: escala,
            );
            expect(tester.takeException(), isNull);
          }, () => _cliente([]));
        });
      }
    }
  }

  group('Noticias', () {
    testWidgets('lista y abre el detalle con el contenido completo', (
      tester,
    ) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, const NoticiasScreen());
        expect(find.text(tituloNoticia), findsOneWidget);

        await tester.tap(find.text(tituloNoticia));
        await tester.pumpAndSettle();

        expect(find.text('Noticia'), findsOneWidget); // AppBar del detalle
        // El botón queda al final: hay que desplazarse hasta verlo.
        await tester.scrollUntilVisible(
          find.text('Ver en remolacha.net'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Ver en remolacha.net'), findsOneWidget);
        expect(
          log.any((r) => r.url.path.endsWith('/noticias/1530365')),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      }, () => _cliente(log));
    });

    testWidgets('si la API falla muestra el error con Reintentar', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const NoticiasScreen());
        expect(find.text('Sin conexión'), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
      }, () => _cliente([], falla: true));
    });
  });

  group('Videos', () {
    testWidgets('muestra los videos con su nombre', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const VideosScreen());
        expect(find.text(nombreVideo), findsOneWidget);
        expect(find.byIcon(Icons.play_arrow), findsNWidgets(3));
      }, () => _cliente([]));
    });
  });

  group('Foro', () {
    testWidgets('lista las preguntas con su número de respuestas', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const ForoScreen());
        expect(find.text(tituloPregunta), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
      }, () => _cliente([]));
    });

    testWidgets('buscar espera un momento y filtra en el servidor', (
      tester,
    ) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, const ForoScreen());
        log.clear();

        await tester.enterText(find.byType(TextField).first, 'factura');
        await tester.pump(const Duration(milliseconds: 100));
        expect(log, isEmpty); // todavía esperando (debounce)

        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(log.single.url.queryParameters['buscar'], 'factura');
      }, () => _cliente(log));
    });

    testWidgets('"De mi app" pide alcance=matricula', (tester) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, const ForoScreen());
        log.clear();
        await tester.tap(find.text('De mi app'));
        await tester.pumpAndSettle();
        expect(log.single.url.queryParameters['alcance'], 'matricula');
      }, () => _cliente(log));
    });

    testWidgets('el formulario valida antes de publicar', (tester) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, const ForoScreen());
        log.clear();
        await tester.tap(find.text('Preguntar'));
        await tester.pumpAndSettle();
        expect(find.text('Nueva pregunta'), findsOneWidget);

        await tester.tap(find.text('Publicar'));
        await tester.pumpAndSettle();

        expect(
          find.text('El título debe tener al menos 5 caracteres'),
          findsOneWidget,
        );
        expect(log.where((r) => r.method == 'POST'), isEmpty);
      }, () => _cliente(log));
    });

    testWidgets('publica una pregunta y abre su pantalla', (tester) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, const ForoScreen());
        await tester.tap(find.text('Preguntar'));
        await tester.pumpAndSettle();

        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), '  ¿Cuándo uso el tipo 31? ');
        await tester.enterText(campos.at(1), 'No entiendo la diferencia.');
        await tester.tap(find.text('Publicar'));
        await tester.pumpAndSettle();

        final post = log.firstWhere((r) => r.method == 'POST');
        expect(jsonDecode(post.body), {
          'titulo': '¿Cuándo uso el tipo 31?',
          'contenido': 'No entiendo la diferencia.',
        });
        expect(find.text('Pregunta'), findsOneWidget); // AppBar de la pregunta
        expect(find.text('2 respuestas'), findsOneWidget);
      }, () => _cliente(log));
    });
  });

  group('Pregunta', () {
    Widget pantalla() => const PreguntaScreen(
      preguntaId: '6b0434b6baa7675fcb0865c7',
      titulo: 'x',
    );

    testWidgets('muestra la pregunta y sus respuestas', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, pantalla());
        expect(find.text(tituloPregunta), findsOneWidget);
        expect(find.text('2 respuestas'), findsOneWidget);
        expect(find.text('Respondi yo mismo'), findsOneWidget);
      }, () => _cliente([]));
    });

    testWidgets('no envía una respuesta vacía', (tester) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, pantalla());
        await tester.tap(find.byIcon(Icons.send));
        await tester.pumpAndSettle();
        expect(find.text('Escribe tu respuesta'), findsOneWidget);
        expect(log.where((r) => r.method == 'POST'), isEmpty);
      }, () => _cliente(log));
    });

    testWidgets('envía la respuesta y recarga la pregunta', (tester) async {
      final log = <http.Request>[];
      await http.runWithClient(() async {
        await _montar(tester, pantalla());
        await tester.enterText(find.byType(TextFormField), ' Con RNC ');
        await tester.tap(find.byIcon(Icons.send));
        await tester.pumpAndSettle();

        final post = log.firstWhere((r) => r.method == 'POST');
        expect(
          post.url.path,
          endsWith('/foro/preguntas/6b0434b6baa7675fcb0865c7/respuestas'),
        );
        expect(jsonDecode(post.body), {'contenido': 'Con RNC'});
        // Después de enviar vuelve a pedir la pregunta.
        expect(log.last.method, 'GET');
      }, () => _cliente(log));
    });

    testWidgets('sin desbordes con texto x2 en 320 px', (tester) async {
      await http.runWithClient(() async {
        await _montar(
          tester,
          pantalla(),
          tamano: const Size(320, 568),
          escalaTexto: 2.0,
        );
        expect(tester.takeException(), isNull);
      }, () => _cliente([]));
    });
  });

  testWidgets('modo oscuro sin errores en el foro', (tester) async {
    await http.runWithClient(() async {
      await _montar(tester, const ForoScreen(), brillo: Brightness.dark);
      expect(tester.takeException(), isNull);
    }, () => _cliente([]));
  });
}
