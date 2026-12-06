import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/camara/adjuntos_screen.dart';
import 'package:app_sisfe/features/camara/foto_service.dart';
import 'package:app_sisfe/features/camara/notas_screen.dart';
import 'package:app_sisfe/features/camara/notas_service.dart';
import 'package:app_sisfe/features/camara/perfil_screen.dart';
import 'package:app_sisfe/features/camara/verificar_screen.dart';
import 'package:app_sisfe/features/facturas/factura_detalle_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// PNG de 1x1 píxel: una foto válida para las pruebas.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

http.Response _json(Object cuerpo, [int estado = 200]) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Cuerpo multipart como texto (las fotos son binarias: no es UTF-8).
String _cuerpo(http.Request r) => latin1.decode(r.bodyBytes);

/// API simulada de perfil, adjuntos y verificación. Todo queda en [log].
class _Api {
  final List<http.Request> log = [];
  String? fotoUrl;
  bool llena = false; // 409: la factura ya tiene 5 adjuntos
  final adjuntos = <Map<String, dynamic>>[
    {
      'id': 'a1',
      'categoria': 'recibo',
      'descripcion': 'Recibo firmado',
      'url': 'https://factura.ia3x.com/apix/archivos/x',
      'creado': '2026-12-05T10:00:00-04:00',
    },
  ];

  http.Client cliente() => MockClient((req) async {
    log.add(req);
    final ruta = req.url.path;
    if (ruta.endsWith('/auth/me') && req.method == 'GET') {
      return _json({
        'ok': true,
        'usuario': {
          'nombre': 'Ana',
          'apellido': 'Pérez',
          'correo': 'ana@itla.edu.do',
          'matricula': '20251210',
          'foto_url': fotoUrl,
          'ultimo_login': '2026-12-06T10:00:00-04:00',
          'empresa_configurada': true,
        },
      });
    }
    if (ruta.endsWith('/auth/me/foto')) {
      if (req.method == 'POST') fotoUrl = 'https://factura.ia3x.com/f.jpg';
      if (req.method == 'DELETE') fotoUrl = null;
      return _json({'ok': true}, req.method == 'POST' ? 201 : 200);
    }
    if (ruta.endsWith('/facturas/F1/adjuntos')) {
      if (req.method == 'POST') {
        if (llena) {
          return _json({'ok': false, 'error': 'Ya tiene 5 adjuntos'}, 409);
        }
        return _json({'ok': true}, 201);
      }
      return _json({'ok': true, 'adjuntos': adjuntos});
    }
    if (ruta.endsWith('/facturas/F1/adjuntos/a1') && req.method == 'DELETE') {
      adjuntos.clear();
      return _json({'ok': true});
    }
    if (ruta.endsWith('/facturas/verificar')) {
      final q = req.url.queryParameters;
      if (q['qr'] != null && !q['qr']!.contains('dgii')) {
        return _json({'ok': false, 'error': 'El QR no es de la DGII'}, 422);
      }
      return _json({
        'ok': true,
        'ncf': q['ncf'] ?? 'E310000000001',
        'encontrada': true,
        'valida': true,
        'mensaje': 'La factura coincide con lo emitido.',
        'coincidencias': {
          'rnc_emisor': true,
          'monto_total': true,
          'codigo_seguridad': true,
          'fecha_emision': false,
        },
        'es_mia': true,
        'factura': {
          'id': 'F1',
          'ncf': 'E310000000001',
          'total': 2360,
          'fecha_emision': '23-11-2026',
          'receptor': {'razon_social': 'EMPRESA EJEMPLO SRL'},
        },
      });
    }
    return _json({'ok': false, 'error': 'Ruta no simulada: $ruta'}, 404);
  });
}

Future<void> _montar(
  WidgetTester tester,
  Widget pantalla, {
  Size tamano = const Size(360, 800),
  double escalaTexto = 1.0,
  bool conScaffold = true,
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
        home: conScaffold ? Scaffold(body: pantalla) : pantalla,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Deja terminar la E/S real de archivos (copiar, leer) y refresca la UI.
Future<void> _io(WidgetTester tester) async {
  // Alterna esperas reales (para que el disco responda) con frames simulados
  // (para que corran los `await` de la app) hasta que no quede nada cargando.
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
  late String fotoDePrueba;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    temporal = Directory.systemTemp.createTempSync('camara_test_');
    NotasService.directorioBase = () async => temporal;
    fotoDePrueba = '${temporal.path}${Platform.pathSeparator}foto.png';
    File(fotoDePrueba).writeAsBytesSync(_png);
    // No hay cámara en las pruebas: el selector devuelve siempre esta foto.
    FotoService.selectorDePrueba = (_) async => fotoDePrueba;
  });

  tearDown(() {
    FotoService.selectorDePrueba = null;
    try {
      if (temporal.existsSync()) temporal.deleteSync(recursive: true);
    } on FileSystemException {
      // En Windows el archivo puede seguir abierto un instante; no importa.
    }
  });

  final pantallas = <String, Widget Function()>{
    'Perfil': () => const PerfilScreen(),
    'Notas': () => const NotasScreen(),
    'Verificar': () => const VerificarScreen(),
    'Adjuntos': () => const AdjuntosScreen(facturaId: 'F1', ncf: 'E31'),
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

  group('Perfil', () {
    testWidgets('muestra los datos de la cuenta', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PerfilScreen());
        expect(find.text('Ana Pérez'), findsOneWidget);
        expect(find.text('ana@itla.edu.do'), findsOneWidget);
        expect(find.text('20251210'), findsOneWidget);
        expect(find.text('Agregar foto'), findsOneWidget);
        expect(find.text('Quitar foto'), findsNothing);
      }, _Api().cliente);
    });

    testWidgets('sube la foto como multipart en el campo "foto"', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const PerfilScreen());
        await tester.tap(find.text('Agregar foto'));
        await tester.pump();
        await _io(tester);

        final subida = api.log.firstWhere((r) => r.method == 'POST');
        expect(subida.url.path, endsWith('/auth/me/foto'));
        expect(subida.headers['content-type'], contains('multipart/form-data'));
        expect(_cuerpo(subida), contains('name="foto"'));
        // Tras subirla se recarga el perfil y aparece "Quitar foto".
        expect(find.text('Quitar foto'), findsOneWidget);
        expect(find.text('Cambiar foto'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('quita la foto con DELETE', (tester) async {
      final api = _Api()..fotoUrl = 'https://factura.ia3x.com/f.jpg';
      await http.runWithClient(() async {
        await _montar(tester, const PerfilScreen());
        await tester.tap(find.text('Quitar foto'));
        await tester.pumpAndSettle();
        expect(api.log.any((r) => r.method == 'DELETE'), isTrue);
        expect(find.text('Agregar foto'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('si el usuario cancela la foto no se llama a la API', (
      tester,
    ) async {
      FotoService.selectorDePrueba = (_) async => null;
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const PerfilScreen());
        await tester.tap(find.text('Agregar foto'));
        await tester.pumpAndSettle();
        expect(api.log.where((r) => r.method == 'POST'), isEmpty);
      }, api.cliente);
    });
  });

  group('Adjuntos', () {
    Widget pantalla() =>
        const AdjuntosScreen(facturaId: 'F1', ncf: 'E310000000001');

    testWidgets('lista los adjuntos de la factura', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, pantalla(), conScaffold: false);
        expect(find.text('Adjuntos E310000000001'), findsOneWidget);
        expect(find.text('Recibo'), findsOneWidget);
        expect(find.textContaining('Recibo firmado'), findsOneWidget);
      }, _Api().cliente);
    });

    testWidgets('sube una foto con categoría y descripción', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, pantalla(), conScaffold: false);
        await tester.tap(find.text('Agregar foto'));
        await tester.pump();
        await _io(tester);
        expect(find.text('Datos del adjunto'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Firma en entrega');
        await tester.tap(find.text('Subir'));
        await tester.pump();
        await _io(tester);

        final post = api.log.firstWhere((r) => r.method == 'POST');
        expect(post.url.path, endsWith('/facturas/F1/adjuntos'));
        expect(_cuerpo(post), contains('name="archivo"'));
        expect(_cuerpo(post), contains('name="categoria"'));
        expect(_cuerpo(post), contains('recibo'));
        expect(_cuerpo(post), contains('Firma en entrega'));
        expect(find.text('Adjunto guardado'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('si la API rechaza (409) muestra su mensaje', (tester) async {
      final api = _Api()..llena = true;
      await http.runWithClient(() async {
        await _montar(tester, pantalla(), conScaffold: false);
        await tester.tap(find.text('Agregar foto'));
        await tester.pump();
        await _io(tester);
        await tester.tap(find.text('Subir'));
        await tester.pump();
        await _io(tester);
        expect(find.text('Ya tiene 5 adjuntos'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('elimina un adjunto después de confirmar', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, pantalla(), conScaffold: false);
        await tester.tap(find.byTooltip('Eliminar adjunto'));
        await tester.pumpAndSettle();
        expect(find.text('Eliminar adjunto'), findsOneWidget); // el diálogo
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();
        expect(api.log.any((r) => r.method == 'DELETE'), isTrue);
        expect(find.textContaining('no tiene fotos adjuntas'), findsOneWidget);
      }, api.cliente);
    });
  });

  group('Verificar', () {
    testWidgets('un e-NCF se verifica en mayúsculas con ?ncf=', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const VerificarScreen());
        await tester.enterText(find.byType(TextField), ' e310000000001 ');
        await tester.tap(find.text('Verificar'));
        await tester.pumpAndSettle();

        final llamada = api.log.last;
        expect(llamada.url.queryParameters, {'ncf': 'E310000000001'});
        expect(find.text('Factura válida'), findsOneWidget);
        expect(find.textContaining('EMPRESA EJEMPLO SRL'), findsOneWidget);
        expect(find.textContaining('2,360.00'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('si la factura es mía, "Abrir mi factura" abre su detalle', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const VerificarScreen());
        await tester.enterText(find.byType(TextField), 'E310000000001');
        await tester.tap(find.text('Verificar'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Abrir mi factura'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir mi factura'));
        await tester.pumpAndSettle();
        expect(find.byType(FacturaDetalleScreen), findsOneWidget);
        expect(api.log.any((r) => r.url.path.endsWith('/facturas/F1')), isTrue);
      }, api.cliente);
    });

    testWidgets('una URL de QR se envía en ?qr=', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const VerificarScreen());
        const url = 'https://ecf.dgii.gov.do/testecf/ConsultaTimbre?ENCF=E31';
        await tester.enterText(find.byType(TextField), url);
        await tester.tap(find.text('Verificar'));
        await tester.pumpAndSettle();
        expect(api.log.last.url.queryParameters, {'qr': url});
      }, api.cliente);
    });

    testWidgets('texto vacío pide escribir algo y no llama a la API', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(tester, const VerificarScreen());
        await tester.tap(find.text('Verificar'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Escribe el e-NCF'), findsOneWidget);
        expect(api.log, isEmpty);
      }, api.cliente);
    });

    testWidgets('un QR que no es de la DGII muestra el error de la API', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const VerificarScreen());
        await tester.enterText(find.byType(TextField), 'https://otro.sitio/x');
        await tester.tap(find.text('Verificar'));
        await tester.pumpAndSettle();
        expect(find.text('El QR no es de la DGII'), findsOneWidget);
      }, _Api().cliente);
    });
  });

  group('Notas', () {
    testWidgets('sin notas muestra el estado vacío', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const NotasScreen());
        expect(find.textContaining('Aún no tienes notas'), findsOneWidget);
        expect(find.text('Nueva nota'), findsOneWidget);
      }, _Api().cliente);
    });

    testWidgets('el título es obligatorio', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const NotasScreen());
        await tester.tap(find.text('Nueva nota'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guardar nota'));
        await tester.pumpAndSettle();
        expect(find.text('Escribe un título'), findsOneWidget);
        expect(await NotasService.listar(), isEmpty);
      }, _Api().cliente);
    });

    testWidgets('crea una nota con foto, la lista y la edita', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const NotasScreen());
        await tester.tap(find.text('Nueva nota'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Agregar foto'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Recibo mesa 4',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Pagó en efectivo',
        );
        await tester.tap(find.text('Guardar nota'));
        await tester.pump();
        await _io(tester);

        // Volvió a la lista con la nota nueva.
        expect(find.text('Recibo mesa 4'), findsOneWidget);
        expect(find.text('Pagó en efectivo'), findsOneWidget);

        // La foto se copió a la carpeta de la app (no queda en el caché).
        final guardada = (await tester.runAsync(NotasService.listar))!.single;
        expect(guardada.rutaFoto, isNotNull);
        expect(guardada.rutaFoto, isNot(fotoDePrueba));
        expect(File(guardada.rutaFoto!).existsSync(), isTrue);

        // Editar el título.
        await tester.tap(find.text('Recibo mesa 4'));
        await tester.pumpAndSettle();
        expect(find.text('Editar nota'), findsOneWidget);
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Recibo mesa 5',
        );
        await tester.tap(find.text('Guardar nota'));
        await tester.pump();
        await _io(tester);
        expect(find.text('Recibo mesa 5'), findsOneWidget);
        expect(find.text('Recibo mesa 4'), findsNothing);
      }, _Api().cliente);
    });

    testWidgets('busca por título o texto', (tester) async {
      SharedPreferences.setMockInitialValues({
        'notas_v1': [
          jsonEncode({
            'id': '1',
            'titulo': 'Compras',
            'texto': 'Café',
            'rutaFoto': null,
            'fecha': '2026-12-02',
          }),
          jsonEncode({
            'id': '2',
            'titulo': 'Reunión',
            'texto': 'Con el cliente',
            'rutaFoto': null,
            'fecha': '2026-12-01',
          }),
        ],
      });
      await http.runWithClient(() async {
        await _montar(tester, const NotasScreen());
        expect(find.text('Compras'), findsOneWidget);
        expect(find.text('Reunión'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'cliente');
        await tester.pumpAndSettle();
        expect(find.text('Compras'), findsNothing);
        expect(find.text('Reunión'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'zzz');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No hay notas con esa búsqueda'),
          findsOneWidget,
        );
      }, _Api().cliente);
    });

    testWidgets('elimina una nota después de confirmar', (tester) async {
      SharedPreferences.setMockInitialValues({
        'notas_v1': [
          jsonEncode({
            'id': '1',
            'titulo': 'Borrar esta',
            'texto': '',
            'rutaFoto': null,
            'fecha': '2026-12-02',
          }),
        ],
      });
      await http.runWithClient(() async {
        await _montar(tester, const NotasScreen());
        await tester.tap(find.byTooltip('Eliminar nota'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar'));
        await tester.pumpAndSettle();
        expect(find.text('Borrar esta'), findsNothing);
        expect(find.textContaining('Aún no tienes notas'), findsOneWidget);
      }, _Api().cliente);
    });
  });
}
