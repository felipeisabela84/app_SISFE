import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/camara/foto_service.dart';
import 'package:app_sisfe/features/empresa/empresa_screen.dart';
import 'package:app_sisfe/features/herramientas/tasas_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

http.Response _json(Object cuerpo, [int estado = 200]) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

String _cuerpo(http.Request r) => latin1.decode(r.bodyBytes);

class _Api {
  final List<http.Request> log = [];
  bool configurada = false;
  String? logoUrl;
  bool rechazaGuardar = false;

  Map<String, dynamic> get empresa => {
    'configurada': configurada,
    'nombre': configurada ? 'Repuestos Gómez SRL' : 'Ana Pérez',
    'nombre_comercial': configurada ? 'Repuestos Gómez' : '',
    'direccion': configurada ? 'Calle Duarte 12' : '',
    'telefono': '',
    'correo': 'ana@itla.edu.do',
    'sitio_web': '',
    'logo_url': logoUrl,
    'logo_por_defecto_url': '/apix/empresa/logo-por-defecto',
    'nota': null,
  };

  http.Client cliente() => MockClient((req) async {
    log.add(req);
    final ruta = req.url.path;
    if (ruta.endsWith('/tasas')) {
      final q = req.url.queryParameters;
      return _json({
        'ok': true,
        'base': 'DOP',
        'actualizado': '2026-12-05T20:02:31-04:00',
        'fuente': 'open.er-api.com (referencial)',
        'tasas': [
          {'moneda': 'EUR', 'nombre': 'Euro', 'dop_por_unidad': 70.5},
          {
            'moneda': 'USD',
            'nombre': 'Dólar estadounidense',
            'dop_por_unidad': 61.35,
          },
        ],
        if (q.containsKey('monto'))
          'conversion': {
            'monto': double.parse(q['monto']!),
            'de': q['de'],
            'a': 'DOP',
            'resultado':
                double.parse(q['monto']!) * (q['de'] == 'EUR' ? 70.5 : 61.35),
          },
      });
    }
    if (ruta.endsWith('/empresa/logo')) {
      if (req.method == 'POST') logoUrl = '/apix/archivos/logo123';
      if (req.method == 'DELETE') logoUrl = null;
      return _json({'ok': true}, req.method == 'POST' ? 201 : 200);
    }
    if (ruta.endsWith('/empresa')) {
      if (req.method == 'GET') return _json({'ok': true, 'empresa': empresa});
      if (req.method == 'PUT') {
        if (rechazaGuardar) {
          return _json({'ok': false, 'error': 'El correo no es válido'}, 422);
        }
        configurada = true;
        return _json({
          'ok': true,
          'empresa': {
            ...empresa,
            ...jsonDecode(req.body) as Map<String, dynamic>,
          },
        });
      }
      if (req.method == 'DELETE') {
        configurada = false;
        return _json({'ok': true});
      }
    }
    return _json({'ok': false, 'error': 'Ruta no simulada: $ruta'}, 404);
  });
}

Future<void> _montar(
  WidgetTester tester,
  Widget pantalla, {
  Size tamano = const Size(360, 800),
  double escalaTexto = 1.0,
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
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
        home: Scaffold(body: pantalla),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _io(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  late Directory temporal;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    temporal = Directory.systemTemp.createTempSync('extras_test_');
    final foto = '${temporal.path}${Platform.pathSeparator}logo.png';
    File(foto).writeAsBytesSync(_png);
    FotoService.selectorDePrueba = (_) async => foto;
  });

  tearDown(() {
    FotoService.selectorDePrueba = null;
    try {
      if (temporal.existsSync()) temporal.deleteSync(recursive: true);
    } on FileSystemException {
      // En Windows el archivo puede seguir abierto un instante.
    }
  });

  final pantallas = <String, Widget Function()>{
    'Tasas': () => const TasasScreen(),
    'Empresa': () => const EmpresaScreen(),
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
          }, _Api().cliente);
        });
      }
    }
  }

  group('Tasas', () {
    testWidgets('lista las tasas y convierte 100 USD', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const TasasScreen());
        expect(find.text('Tasas actuales'), findsOneWidget);
        expect(find.text('Dólar estadounidense'), findsOneWidget);
        expect(find.textContaining('6,135.00'), findsWidgets);
        expect(find.textContaining('open.er-api.com'), findsOneWidget);
      }, _Api().cliente);
    });

    testWidgets('al cambiar el monto espera y pide la conversión', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const TasasScreen());
        api.log.clear();

        await tester.enterText(find.byType(TextField), '250');
        await tester.pump(const Duration(milliseconds: 100));
        expect(api.log, isEmpty); // debounce

        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(api.log.single.url.queryParameters, {
          'monto': '250',
          'de': 'USD',
          'a': 'DOP',
        });
      }, api.cliente);
    });

    testWidgets('un monto inválido no llama a la API y muestra —', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const TasasScreen());
        api.log.clear();
        await tester.enterText(find.byType(TextField), 'abc');
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();
        expect(api.log, isEmpty);
        expect(find.text('—'), findsOneWidget);
      }, api.cliente);
    });
  });

  group('Mi empresa', () {
    testWidgets('sin configurar avisa y precarga los datos del usuario', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        expect(find.textContaining('aún no está configurada'), findsOneWidget);
        expect(find.text('Ana Pérez'), findsOneWidget);
        expect(find.text('Subir logo'), findsOneWidget);
        expect(find.text('Quitar logo'), findsNothing);
        expect(find.textContaining('Restablecer'), findsNothing);
      }, _Api().cliente);
    });

    testWidgets('valida razón social, correo y sitio web', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), 'A'); // razón social
        await tester.enterText(campos.at(4), 'no-es-correo');
        await tester.enterText(campos.at(5), 'www.sinhttp.com');
        await tester.ensureVisible(find.text('Guardar datos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar datos'));
        await tester.pumpAndSettle();

        expect(find.text('Escribe al menos 2 caracteres'), findsOneWidget);
        expect(find.text('Escribe un correo válido'), findsOneWidget);
        expect(
          find.text('Debe empezar con http:// o https://'),
          findsOneWidget,
        );
        expect(api.log.where((r) => r.method == 'PUT'), isEmpty);
      }, api.cliente);
    });

    testWidgets('guarda los datos con PUT /empresa', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), '  Repuestos Gómez SRL ');
        await tester.enterText(campos.at(3), '809-555-4321');
        await tester.enterText(campos.at(5), 'https://repuestosgomez.do');
        await tester.ensureVisible(find.text('Guardar datos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar datos'));
        await tester.pumpAndSettle();

        final put = api.log.firstWhere((r) => r.method == 'PUT');
        final cuerpo = jsonDecode(put.body) as Map<String, dynamic>;
        expect(cuerpo['nombre'], 'Repuestos Gómez SRL');
        expect(cuerpo['telefono'], '809-555-4321');
        expect(cuerpo['sitio_web'], 'https://repuestosgomez.do');
        expect(find.text('Datos de la empresa guardados'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('si la API rechaza, muestra su mensaje', (tester) async {
      final api = _Api()..rechazaGuardar = true;
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        await tester.ensureVisible(find.text('Guardar datos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar datos'));
        await tester.pumpAndSettle();
        expect(find.text('El correo no es válido'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('sube el logo como multipart en el campo "logo"', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        await tester.tap(find.text('Subir logo'));
        await tester.pump();
        await _io(tester);

        final post = api.log.firstWhere((r) => r.method == 'POST');
        expect(post.url.path, endsWith('/empresa/logo'));
        expect(_cuerpo(post), contains('name="logo"'));
        // Recargó la empresa: ahora hay logo propio.
        expect(find.text('Cambiar logo'), findsOneWidget);
        expect(find.text('Quitar logo'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('quita el logo con DELETE', (tester) async {
      final api = _Api()..logoUrl = '/apix/archivos/logo123';
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        await tester.tap(find.text('Quitar logo'));
        await tester.pumpAndSettle();
        expect(
          api.log.any(
            (r) => r.method == 'DELETE' && r.url.path.endsWith('/empresa/logo'),
          ),
          isTrue,
        );
        expect(find.text('Subir logo'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('restablecer pide confirmación y borra los datos', (
      tester,
    ) async {
      final api = _Api()..configurada = true;
      await http.runWithClient(() async {
        await _montar(tester, const EmpresaScreen());
        await tester.ensureVisible(find.textContaining('Restablecer a mis'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Restablecer a mis'));
        await tester.pumpAndSettle();
        expect(find.text('Restablecer datos'), findsOneWidget); // diálogo
        await tester.tap(find.text('Restablecer'));
        await tester.pumpAndSettle();

        expect(
          api.log.any(
            (r) => r.method == 'DELETE' && r.url.path.endsWith('/empresa'),
          ),
          isTrue,
        );
        expect(find.textContaining('aún no está configurada'), findsOneWidget);
      }, api.cliente);
    });
  });
}
