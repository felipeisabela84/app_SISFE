import 'dart:convert';

import 'package:app_sisfe/features/emitir/calcular_service.dart';
import 'package:app_sisfe/models/calculo_factura.dart';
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

// Respuesta real de POST /facturas/calcular (sin la lista de items).
const _calculo = {
  'tipo_ecf': '31',
  'cantidad_items': 1,
  'descuentos': 0,
  'subtotal': 700,
  'total_itbis': 126,
  'total': 826,
  'envio_dgii': 'e-CF completo',
  'valida_para_emitir': false,
  'avisos': ['e-CF 31 requiere rnc_receptor y razon_social_receptor.'],
};

Future<CalculoFactura?> _llamar(
  WidgetTester tester,
  http.Client Function() cliente,
  Map<String, dynamic> cuerpo,
) async {
  CalculoFactura? resultado;
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  await http.runWithClient(() async {
    resultado = await tester.runAsync<CalculoFactura?>(
      () => calcularAntesDeEmitir(ctx, cuerpo),
    );
    await tester.pump();
  }, cliente);
  return resultado;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets(
    'devuelve totales y avisos de la API y envía el cuerpo tal cual',
    (tester) async {
      late http.Request enviada;
      final r = await _llamar(
        tester,
        () => MockClient((req) async {
          enviada = req;
          return _json({'ok': true, 'calculo': _calculo});
        }),
        {'tipo_ecf': '31', 'items': []},
      );
      expect(enviada.method, 'POST');
      expect(enviada.url.path, endsWith('/facturas/calcular'));
      expect(jsonDecode(enviada.body)['tipo_ecf'], '31');
      expect(r!.subtotal, 700);
      expect(r.totalItbis, 126);
      expect(r.total, 826);
      expect(r.validaParaEmitir, isFalse);
      expect(r.avisos, [
        'e-CF 31 requiere rnc_receptor y razon_social_receptor.',
      ]);
    },
  );

  testWidgets('si la API rechaza, muestra su mensaje y devuelve null', (
    tester,
  ) async {
    final r = await _llamar(
      tester,
      () => MockClient(
        (_) async => _json({
          'ok': false,
          'error': 'items es obligatorio',
          'codigo': 'ITEMS_REQUERIDOS',
        }, 422),
      ),
      {'tipo_ecf': '32'},
    );
    expect(r, isNull);
    expect(find.textContaining('items es obligatorio'), findsOneWidget);
  });
}
