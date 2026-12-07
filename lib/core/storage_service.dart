import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'token';
  static const _cambioKey = 'cambio_obligatorio';

  static Future<void> guardarToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<String?> leerToken() => _storage.read(key: _tokenKey);

  static Future<void> borrarToken() => _storage.delete(key: _tokenKey);

  static Future<void> marcarCambioObligatorio() =>
      _storage.write(key: _cambioKey, value: '1');

  static Future<bool> cambioObligatorio() async =>
      (await _storage.read(key: _cambioKey)) == '1';

  static Future<void> limpiarCambioObligatorio() =>
      _storage.delete(key: _cambioKey);
}