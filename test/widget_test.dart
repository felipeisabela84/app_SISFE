import 'dart:convert';

import 'package:app_sisfe/core/config.dart';
import 'package:app_sisfe/core/home_screen.dart';
import 'package:app_sisfe/features/auth/login_screen.dart';
import 'package:app_sisfe/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

http.Response _json(Object cuerpo, [int estado = 200]) => http.Response(
  jsonEncode(cuerpo),
  estado,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _usuario = {
  'ok': true,
  'usuario': {
    'id': 'u1',
    'matricula': '20251210',
    'correo': 'ana@itla.edu.do',
    'nombre': 'Ana',
    'apellido': 'Pérez',
    'empresa_configurada': true,
  },
};

class _Api {
  final List<http.Request> log = [];
  bool loginValido = true;

  http.Client cliente() => MockClient((req) async {
    log.add(req);
    final ruta = req.url.path;
    if (ruta.endsWith('/auth/login')) {
      return loginValido
          ? _json({'ok': true, 'token': '20251210.abc123'})
          : _json({'ok': false, 'error': 'Correo o clave incorrectos'}, 401);
    }
    if (ruta.endsWith('/auth/me')) return _json(_usuario);
    return _json({'ok': false, 'error': 'Ruta no simulada: $ruta'}, 404);
  });
}

Future<void> _abrirApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MiApp());
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('la matrícula del equipo está configurada', () {
    expect(Config.matricula, '20251210');
    expect(Config.baseUrl, 'https://factura.ia3x.com/apix');
  });

  testWidgets('sin sesión la app abre el inicio de sesión', (tester) async {
    await _abrirApp(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('con sesión guardada la app abre el inicio', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'token': '20251210.abc123'});
    final api = _Api();
    await http.runWithClient(() async {
      await _abrirApp(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    }, api.cliente);
  });

  group('Inicio de sesión', () {
    testWidgets('valida correo y clave antes de llamar a la API', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _abrirApp(tester);
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
        expect(find.text('Escribe tu correo'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).first, 'sin-arroba');
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
        expect(find.text('Correo no válido'), findsOneWidget);
        expect(api.log, isEmpty);
      }, api.cliente);
    });

    testWidgets('si la API rechaza, muestra su mensaje y sigue en el login', (
      tester,
    ) async {
      final api = _Api()..loginValido = false;
      await http.runWithClient(() async {
        await _abrirApp(tester);
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'ana@itla.edu.do',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'secreta1');
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
        expect(find.text('Correo o clave incorrectos'), findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('entra con la matrícula como Authorization y guarda el token', (
      tester,
    ) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _abrirApp(tester);
        await tester.enterText(
          find.byType(TextFormField).at(0),
          ' ana@itla.edu.do ',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'secreta1');
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();

        final login = api.log.firstWhere(
          (r) => r.url.path.endsWith('/auth/login'),
        );
        expect(login.headers['Authorization'], Config.matricula);
        expect(jsonDecode(login.body), {
          'correo': 'ana@itla.edu.do',
          'clave': 'secreta1',
        });
        expect(find.byType(HomeScreen), findsOneWidget);
        // Con sesión, las llamadas siguientes usan el token (sin "Bearer").
        final me = api.log.firstWhere((r) => r.url.path.endsWith('/auth/me'));
        expect(me.headers['Authorization'], '20251210.abc123');
      }, api.cliente);
    });
  });
}
