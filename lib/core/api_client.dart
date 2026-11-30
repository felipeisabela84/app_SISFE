import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config.dart';
import 'storage_service.dart';

class ApiException implements Exception {
  final String mensaje;
  final String? codigo;
  final int? statusCode;
  ApiException(this.mensaje, {this.codigo, this.statusCode});

  @override
  String toString() => mensaje;
}

class ApiClient {
  static void Function()? onSesionExpirada;

  static Future<Map<String, String>> _headers() async {
    final token = await StorageService.leerToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': token ?? Config.matricula,
    };
  }

  static Uri _uri(String ruta) => Uri.parse('${Config.baseUrl}$ruta');

  static Future<Map<String, dynamic>> get(String ruta) async {
    final resp = await http.get(_uri(ruta), headers: await _headers());
    return _procesar(resp);
  }

  static Future<Map<String, dynamic>> post(String ruta,
      [Map<String, dynamic>? cuerpo]) async {
    final resp = await http.post(_uri(ruta),
        headers: await _headers(), body: jsonEncode(cuerpo ?? {}));
    return _procesar(resp);
  }

  static Future<Map<String, dynamic>> put(String ruta,
      Map<String, dynamic> cuerpo) async {
    final resp = await http.put(_uri(ruta),
        headers: await _headers(), body: jsonEncode(cuerpo));
    return _procesar(resp);
  }

  static Future<Map<String, dynamic>> delete(String ruta) async {
    final resp = await http.delete(_uri(ruta), headers: await _headers());
    return _procesar(resp);
  }

  static Future<Map<String, dynamic>> _procesar(http.Response resp) async {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respuesta inesperada del servidor',
          statusCode: resp.statusCode);
    }

    // 401 con sesión guardada = el token expiró: volver al login
    if (resp.statusCode == 401 && await StorageService.leerToken() != null) {
      await StorageService.borrarToken();
      onSesionExpirada?.call();
    }

    if (resp.statusCode == 429) {
      final msg = data['error']?.toString() ?? 'Demasiadas solicitudes.';
      final espera = data['reintentar_en'];
      throw ApiException(
          espera != null ? '$msg (reintentar en: $espera)' : msg,
          codigo: data['codigo']?.toString(),
          statusCode: 429);
    }

    if (data['ok'] == false || resp.statusCode >= 400) {
      throw ApiException(data['error']?.toString() ?? 'Error del servidor',
          codigo: data['codigo']?.toString(), statusCode: resp.statusCode);
    }
    return data;
  }
}