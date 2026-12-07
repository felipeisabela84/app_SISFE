import 'dart:convert';

import 'package:app_sisfe/features/camara/adjuntos_screen.dart';
import 'package:app_sisfe/features/facturas/factura_detalle_screen.dart';
import 'package:app_sisfe/features/facturas/mapa_facturas_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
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

Map<String, dynamic> _factura({
  String id = '6b1470a107c24331fe01c858',
  String ncf = 'E320000002002',
  String estado = 'aceptado',
  Map<String, dynamic>? ubicacion = const {
    'latitud': 18.535833,
    'longitud': -69.897156,
  },
  String mensaje = '',
}) => {
  'id': id,
  'tipo_ecf': '32',
  'tipo_nombre': 'Factura de Consumo',
  'ncf': ncf,
  'fecha_emision': '2026-12-05',
  'receptor': {'rnc': null, 'razon_social': null, 'direccion': null},
  'subtotal': 350,
  'total_itbis': 63,
  'total': 413,
  'estado_dgii': estado,
  'mensaje_dgii': mensaje,
  'ubicacion': ubicacion,
  'anulada': false,
  'items': [
    {
      'linea': 1,
      'descripcion': 'Café oficina',
      'cantidad': 1,
      'precio_unitario': 350,
      'tasa_itbis': 18,
      'itbis': 63,
      'subtotal': 350,
    },
  ],
  'notas': '',
  'emisor': {'rnc': '131110193', 'razon_social': 'En3tech'},
  'notas_relacionadas': [],
  'adjuntos': [],
};

class _Api {
  final List<http.Request> log = [];
  Map<String, dynamic> detalle = _factura();
  List<Map<String, dynamic>> lista = [];
  bool falla = false;

  http.Client cliente() => MockClient((req) async {
    log.add(req);
    final ruta = req.url.path;
    if (falla) {
      return _json({'ok': false, 'error': 'Factura no encontrada'}, 404);
    }
    if (ruta.endsWith('/compartir')) {
      return _json({
        'ok': true,
        'url': 'https://factura.ia3x.com/apix/archivos/abc',
        'expira': '2026-12-06T16:00:00-04:00',
        'horas': 24,
        'whatsapp_url': 'https://wa.me/?text=hola',
        'mailto_url': 'mailto:?subject=Factura',
      }, 201);
    }
    if (ruta.endsWith('/adjuntos')) return _json({'ok': true, 'adjuntos': []});
    if (RegExp(r'/facturas/[^/]+$').hasMatch(ruta)) {
      return _json({'ok': true, 'factura': detalle});
    }
    if (ruta.endsWith('/facturas')) {
      return _json({'ok': true, 'total': lista.length, 'facturas': lista});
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
        home: pantalla,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('colores y nombres de estado', () {
    test('verde aceptada, naranja enviada, rojo rechazada', () {
      expect(colorEstadoFactura('aceptado'), Colors.green);
      expect(colorEstadoFactura('aceptado_obs'), Colors.green);
      expect(colorEstadoFactura('enviado'), Colors.orange);
      expect(colorEstadoFactura('rechazado'), Colors.red);
    });

    test('aceptado_obs se explica con palabras', () {
      expect(nombreEstadoFactura('aceptado_obs'), 'Aceptada con observaciones');
      expect(nombreEstadoFactura(''), 'Sin estado');
    });
  });

  group('Detalle de factura', () {
    for (final t in {
      '320x568': const Size(320, 568),
      '360x800': const Size(360, 800),
      '900x1200': const Size(900, 1200),
    }.entries) {
      for (final escala in [1.0, 2.0]) {
        testWidgets('sin desbordes en ${t.key}, texto x$escala', (
          tester,
        ) async {
          await http.runWithClient(() async {
            await _montar(
              tester,
              const FacturaDetalleScreen(facturaId: '6b1470a107c24331fe01c858'),
              tamano: t.value,
              escalaTexto: escala,
            );
            expect(tester.takeException(), isNull);
          }, _Api().cliente);
        });
      }
    }

    testWidgets('muestra NCF, estado, items y totales', (tester) async {
      final api = _Api();
      await http.runWithClient(() async {
        await _montar(
          tester,
          const FacturaDetalleScreen(facturaId: '6b1470a107c24331fe01c858'),
        );
        expect(find.text('E320000002002'), findsOneWidget);
        expect(find.text('Aceptada'), findsOneWidget);
        expect(find.text('Café oficina'), findsOneWidget);
        expect(find.text('Consumidor final'), findsOneWidget);
        expect(find.textContaining('413.00'), findsWidgets);
        expect(
          api.log.single.url.path,
          endsWith('/facturas/6b1470a107c24331fe01c858'),
        );
      }, api.cliente);
    });

    testWidgets('aceptado_obs y rechazada con su mensaje', (tester) async {
      final api = _Api()
        ..detalle = _factura(estado: 'rechazado', mensaje: 'e-NCF duplicado');
      await http.runWithClient(() async {
        await _montar(tester, const FacturaDetalleScreen(facturaId: 'x'));
        expect(find.text('Rechazada'), findsOneWidget);
        expect(find.text('e-NCF duplicado'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('sin ubicación no muestra la sección', (tester) async {
      final api = _Api()..detalle = _factura(ubicacion: null);
      await http.runWithClient(() async {
        await _montar(tester, const FacturaDetalleScreen(facturaId: 'x'));
        expect(find.text('Ubicación de emisión'), findsNothing);
      }, api.cliente);
    });

    testWidgets('error de la API con botón para reintentar', (tester) async {
      final api = _Api()..falla = true;
      await http.runWithClient(() async {
        await _montar(tester, const FacturaDetalleScreen(facturaId: 'x'));
        expect(find.textContaining('Factura no encontrada'), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
        api.falla = false;
        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();
        expect(find.text('Café oficina'), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('Compartir pide el enlace y ofrece WhatsApp, correo y copiar', (
      tester,
    ) async {
      final api = _Api();
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiado = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await http.runWithClient(() async {
        await _montar(tester, const FacturaDetalleScreen(facturaId: 'abc123'));
        await tester.ensureVisible(find.text('Compartir'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compartir'));
        await tester.pumpAndSettle();

        final post = api.log.firstWhere((r) => r.method == 'POST');
        expect(post.url.path, endsWith('/facturas/abc123/compartir'));
        expect(jsonDecode(post.body), {'horas': 24});
        expect(find.text('Enviar por WhatsApp'), findsOneWidget);
        expect(find.text('Enviar por correo'), findsOneWidget);
        expect(find.text('Copiar enlace'), findsOneWidget);

        await tester.tap(find.text('Copiar enlace'));
        await tester.pumpAndSettle();
        expect(find.text('Enlace copiado'), findsOneWidget);
        expect(copiado, 'https://factura.ia3x.com/apix/archivos/abc');
      }, api.cliente);
    });

    testWidgets('Adjuntos abre la pantalla de adjuntos de esa factura', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const FacturaDetalleScreen(facturaId: 'abc123'));
        await tester.ensureVisible(find.text('Adjuntos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Adjuntos'));
        await tester.pumpAndSettle();
        expect(find.byType(AdjuntosScreen), findsOneWidget);
      }, _Api().cliente);
    });
  });

  group('Mapa de facturas', () {
    testWidgets('sin facturas con ubicación muestra el estado vacío', (
      tester,
    ) async {
      final api = _Api()..lista = [_factura(ubicacion: null)];
      await http.runWithClient(() async {
        await _montar(tester, const Scaffold(body: MapaFacturasScreen()));
        expect(
          find.textContaining('Aún no hay facturas con ubicación'),
          findsOneWidget,
        );
        expect(find.byType(FlutterMap), findsNothing);
      }, api.cliente);
    });

    testWidgets('un marcador por factura con ubicación', (tester) async {
      final api = _Api()
        ..lista = [
          _factura(id: 'a', ncf: 'E320000000001'),
          _factura(id: 'b', ncf: 'E320000000002', estado: 'rechazado'),
          _factura(id: 'c', ncf: 'E320000000003', ubicacion: null),
        ];
      await http.runWithClient(() async {
        await _montar(tester, const Scaffold(body: MapaFacturasScreen()));
        expect(find.byType(FlutterMap), findsOneWidget);
        expect(find.byIcon(Icons.location_on), findsNWidgets(2));
        expect(api.log.single.url.queryParameters['por_pagina'], '100');
      }, api.cliente);
    });

    testWidgets('tocar un marcador muestra el resumen y abre el detalle', (
      tester,
    ) async {
      final api = _Api()..lista = [_factura(id: 'a', ncf: 'E320000000001')];
      await http.runWithClient(() async {
        await _montar(tester, const Scaffold(body: MapaFacturasScreen()));
        await tester.tap(find.byIcon(Icons.location_on));
        await tester.pumpAndSettle();
        expect(find.text('E320000000001'), findsOneWidget);
        expect(find.textContaining('Aceptada'), findsOneWidget);

        await tester.tap(find.text('E320000000001'));
        await tester.pumpAndSettle();
        expect(find.byType(FacturaDetalleScreen), findsOneWidget);
      }, api.cliente);
    });

    testWidgets('error de red muestra el mensaje y reintenta', (tester) async {
      final api = _Api()..falla = true;
      await http.runWithClient(() async {
        await _montar(tester, const Scaffold(body: MapaFacturasScreen()));
        expect(find.text('Reintentar'), findsOneWidget);
      }, api.cliente);
    });
  });
}
