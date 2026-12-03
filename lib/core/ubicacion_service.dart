import 'package:geolocator/geolocator.dart';

class UbicacionException implements Exception {
  final String mensaje;
  UbicacionException(this.mensaje);

  @override
  String toString() => mensaje;
}

class UbicacionService {
  static Future<Position> obtener() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw UbicacionException('Activa la ubicación (GPS) del teléfono.');
    }
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied) {
      throw UbicacionException(
        'Necesitamos el permiso de ubicación para emitir la factura.',
      );
    }
    if (permiso == LocationPermission.deniedForever) {
      throw UbicacionException(
        'El permiso de ubicación está bloqueado. Actívalo en los ajustes del teléfono.',
      );
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } catch (_) {
      throw UbicacionException(
        'No se pudo obtener tu ubicación. Intenta de nuevo.',
      );
    }
  }
}