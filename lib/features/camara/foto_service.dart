import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

class FotoException implements Exception {
  final String mensaje;
  FotoException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Tomar una foto con la cámara o elegirla de la galería.
/// Las fotos se reducen a 1600 px y calidad 80 para quedar muy por debajo
/// del límite de 6 MB de la API.
class FotoService {
  static final _selector = ImagePicker();

  /// Permite sustituir el selector en las pruebas (no hay cámara en los tests).
  @visibleForTesting
  static Future<String?> Function(BuildContext context)? selectorDePrueba;

  /// Pregunta "Cámara o Galería" y devuelve la ruta de la foto,
  /// o `null` si el usuario cancela.
  static Future<String?> elegir(BuildContext context) async {
    final prueba = selectorDePrueba;
    if (prueba != null) return prueba(context);

    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (origen == null) return null;
    return tomar(origen);
  }

  static Future<String?> tomar(ImageSource origen) async {
    try {
      final foto = await _selector.pickImage(
        source: origen,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      return foto?.path;
    } on PlatformException catch (e) {
      final denegado = e.code.contains('denied') || e.code.contains('access');
      throw FotoException(
        denegado
            ? 'No hay permiso para usar la cámara o la galería. '
                  'Actívalo en los ajustes de la app.'
            : 'No se pudo obtener la foto.',
      );
    }
  }
}
