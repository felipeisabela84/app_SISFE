import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/dashboard/dashboard_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

http.Client _clienteFalso({bool fallaEstadisticas = false}) {
  final estadisticas = File('test/dashboard/estadisticas_ejemplo.json')
      .readAsStringSync();
  return MockClient((req) async {
    final cabeceras = {'content-type': 'application/json; charset=utf-8'};
    if (req.url.path.endsWith('/estadisticas')) {
      return fallaEstadisticas
          ? http.Response(
              jsonEncode({'ok': false, 'error': 'Servidor caído'}),
              500,
              headers: cabeceras,
            )
          : http.Response(estadisticas, 200, headers: cabeceras);
    }
    return http.Response(
      jsonEncode({
        'ok': true,
        'usuario': {'nombre': 'Ana', 'empresa_configurada': true},
      }),
      200,
      headers: cabeceras,
    );
  });
}

Future<void> _montar(
  WidgetTester tester, {
  required Size tamano,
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
        home: const Scaffold(body: DashboardScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final tamanos = {
    'teléfono pequeño 320x568': const Size(320, 568),
    'teléfono 360x800': const Size(360, 800),
    'tablet 900x1200': const Size(900, 1200),
  };

  for (final e in tamanos.entries) {
    for (final escala in [1.0, 2.0]) {
      testWidgets('sin desbordes en ${e.key}, texto x$escala', (tester) async {
        await http.runWithClient(() async {
          await _montar(tester, tamano: e.value, escalaTexto: escala);
          expect(find.text('Hola, Ana'), findsOneWidget);
          expect(find.text('Total facturas'), findsOneWidget);
          expect(find.text('5'), findsOneWidget);
          expect(find.text('Rechazadas'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }, _clienteFalso);
      });
    }
  }

  testWidgets('modo oscuro sin errores', (tester) async {
    await http.runWithClient(() async {
      await _montar(
        tester,
        tamano: const Size(360, 800),
        brillo: Brightness.dark,
      );
      expect(find.text('Total facturado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, _clienteFalso);
  });

  testWidgets('muestra el error de la API y permite reintentar', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await _montar(tester, tamano: const Size(360, 800));
      expect(find.text('Servidor caído'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    }, () => _clienteFalso(fallaEstadisticas: true));
  });
}
