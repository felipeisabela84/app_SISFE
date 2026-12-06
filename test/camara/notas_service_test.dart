import 'dart:io';

import 'package:app_sisfe/features/camara/nota_model.dart';
import 'package:app_sisfe/features/camara/notas_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory temporal;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    temporal = Directory.systemTemp.createTempSync('notas_test_');
    NotasService.directorioBase = () async => temporal;
  });

  tearDown(() {
    if (temporal.existsSync()) temporal.deleteSync(recursive: true);
  });

  Nota nota(String id, String fecha, {String? foto}) => Nota(
    id: id,
    titulo: 'Título $id',
    texto: 'Texto $id',
    rutaFoto: foto,
    fecha: fecha,
  );

  group('Nota', () {
    test('toJson / fromJson conservan los datos', () {
      final n = nota('1', '2026-12-06T10:00:00', foto: '/tmp/a.jpg');
      final copia = Nota.fromJson(n.toJson());
      expect(copia.id, '1');
      expect(copia.titulo, 'Título 1');
      expect(copia.rutaFoto, '/tmp/a.jpg');
      expect(copia.fecha, '2026-12-06T10:00:00');
    });

    test('una ruta vacía se lee como sin foto', () {
      expect(Nota.fromJson({'id': '1', 'rutaFoto': ''}).rutaFoto, isNull);
    });
  });

  group('NotasService', () {
    test('sin notas devuelve una lista vacía', () async {
      expect(await NotasService.listar(), isEmpty);
    });

    test('guarda y lista, la más reciente primero', () async {
      await NotasService.guardar(nota('a', '2026-12-01T09:00:00'));
      await NotasService.guardar(nota('b', '2026-12-05T09:00:00'));
      await NotasService.guardar(nota('c', '2026-12-03T09:00:00'));
      final ids = (await NotasService.listar()).map((n) => n.id).toList();
      expect(ids, ['b', 'c', 'a']);
    });

    test('guardar con el mismo id reemplaza la nota', () async {
      await NotasService.guardar(nota('a', '2026-12-01T09:00:00'));
      await NotasService.guardar(
        nota('a', '2026-12-01T09:00:00').copyWith(titulo: 'Editada'),
      );
      final notas = await NotasService.listar();
      expect(notas, hasLength(1));
      expect(notas.single.titulo, 'Editada');
    });

    test('una nota dañada no impide ver las demás', () async {
      SharedPreferences.setMockInitialValues({
        'notas_v1': [
          'esto no es json',
          '{"id":"ok","titulo":"Buena","texto":"","rutaFoto":null,"fecha":"2026-12-01"}',
        ],
      });
      final notas = await NotasService.listar();
      expect(notas.map((n) => n.id), ['ok']);
    });

    test('guardarFoto copia el archivo a la carpeta de la app', () async {
      final origen = File('${temporal.path}${Platform.pathSeparator}camara.jpg')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final destino = await NotasService.guardarFoto(origen.path);
      expect(destino, isNot(origen.path));
      expect(destino, contains('notas'));
      expect(File(destino).readAsBytesSync(), [1, 2, 3, 4]);
    });

    test('eliminar borra la nota y su foto', () async {
      final origen = File('${temporal.path}${Platform.pathSeparator}x.jpg')
        ..writeAsBytesSync([9]);
      final ruta = await NotasService.guardarFoto(origen.path);
      final n = nota('a', '2026-12-01T09:00:00', foto: ruta);
      await NotasService.guardar(n);

      await NotasService.eliminar(n);

      expect(await NotasService.listar(), isEmpty);
      expect(File(ruta).existsSync(), isFalse);
    });

    test('eliminar no falla si la foto ya no existe', () async {
      final n = nota(
        'a',
        '2026-12-01T09:00:00',
        foto: '${temporal.path}/no.jpg',
      );
      await NotasService.guardar(n);
      await NotasService.eliminar(n);
      expect(await NotasService.listar(), isEmpty);
    });
  });
}
