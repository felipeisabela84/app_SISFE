import 'dart:convert';
import 'dart:io';

import 'package:app_sisfe/features/dashboard/estadisticas_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Respuesta real de GET /estadisticas (cuenta demo), recortada.
  final json = jsonDecode(
    File('test/dashboard/estadisticas_ejemplo.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('lee el resumen y las series', () {
    final e = Estadisticas.fromJson(json);
    expect(e.resumen.total, 6195);
    expect(e.resumen.itbis, 945);
    expect(e.porDia, hasLength(3));
    expect(e.porMes.last.periodo, '2026-12');
    expect(e.porTipo.single.nombre, 'Factura de Consumo');
    expect(e.topProductos.first.descripcion, 'Instalación');
  });

  test('cuenta rechazadas aunque resumen.facturas no las incluya', () {
    final e = Estadisticas.fromJson(json);
    expect(e.resumen.facturas, 4);
    expect(e.aceptadas, 4);
    expect(e.pendientes, 0);
    expect(e.rechazadas, 1);
    expect(e.totalFacturas, 5);
  });

  test('aceptado_obs cuenta como aceptada y enviado como pendiente', () {
    final e = Estadisticas.fromJson({
      'por_estado': {'enviado': 2, 'aceptado': 1, 'aceptado_obs': 3},
    });
    expect(e.aceptadas, 4);
    expect(e.pendientes, 2);
    expect(e.totalFacturas, 6);
  });

  test('tolera una respuesta vacía o con números como texto', () {
    final vacio = Estadisticas.fromJson({});
    expect(vacio.totalFacturas, 0);
    expect(vacio.porDia, isEmpty);

    final texto = Estadisticas.fromJson({
      'resumen': {'total': '1500.50', 'facturas': '3'},
    });
    expect(texto.resumen.total, 1500.5);
    expect(texto.resumen.facturas, 3);
  });
}
