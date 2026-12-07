import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nota_model.dart';

/// Guarda y consulta las notas en el teléfono (`shared_preferences`).
/// Las fotos se copian a la carpeta de documentos de la app para que no se
/// pierdan cuando Android limpie el caché de la cámara.
class NotasService {
  static const _clave = 'notas_v1';

  /// Carpeta donde se guardan las fotos; se puede sustituir en las pruebas.
  @visibleForTesting
  static Future<Directory> Function() directorioBase =
      getApplicationDocumentsDirectory;

  /// Notas guardadas, la más reciente primero.
  static Future<List<Nota>> listar() async {
    final prefs = await SharedPreferences.getInstance();
    final guardadas = prefs.getStringList(_clave) ?? const [];
    final notas = <Nota>[];
    for (final s in guardadas) {
      try {
        notas.add(Nota.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {
        // Una nota dañada no debe impedir ver las demás.
      }
    }
    notas.sort((a, b) => b.fecha.compareTo(a.fecha));
    return notas;
  }

  /// Crea la nota o reemplaza la que tenga el mismo `id`.
  static Future<void> guardar(Nota nota) async {
    final notas = await listar();
    final i = notas.indexWhere((n) => n.id == nota.id);
    if (i >= 0) {
      notas[i] = nota;
    } else {
      notas.add(nota);
    }
    await _escribir(notas);
  }

  /// Borra la nota y su foto.
  static Future<void> eliminar(Nota nota) async {
    final notas = await listar();
    notas.removeWhere((n) => n.id == nota.id);
    await _escribir(notas);
    await borrarFoto(nota.rutaFoto);
  }

  /// Copia [origen] a la carpeta de la app y devuelve la nueva ruta.
  static Future<String> guardarFoto(String origen) async {
    final base = await directorioBase();
    final carpeta = Directory('${base.path}${Platform.pathSeparator}notas');
    await carpeta.create(recursive: true);
    final destino = File(
      '${carpeta.path}${Platform.pathSeparator}'
      '${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await File(origen).copy(destino.path);
    return destino.path;
  }

  static Future<void> borrarFoto(String? ruta) async {
    if (ruta == null) return;
    try {
      final f = File(ruta);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Si no se puede borrar el archivo, la nota se elimina igual.
    }
  }

  static Future<void> _escribir(List<Nota> notas) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_clave, [
      for (final n in notas) jsonEncode(n.toJson()),
    ]);
  }
}
