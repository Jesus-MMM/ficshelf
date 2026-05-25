import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageDataSource {
  final FlutterSecureStorage _storage;

  SecureStorageDataSource(this._storage);

  Future<void> saveCredentials(String username, String password) async {
    await _storage.write(key: 'ao3_username', value: username);
    await _storage.write(key: 'ao3_password', value: password);
  }

  Future<Map<String, String?>> getCredentials() async {
    final username = await _storage.read(key: 'ao3_username');
    final password = await _storage.read(key: 'ao3_password');
    return {'username': username, 'password': password};
  }

  Future<void> clearCredentials() async {
    await _storage.delete(key: 'ao3_username');
    await _storage.delete(key: 'ao3_password');
  }

  Future<bool> hasCredentials() async {
    final username = await _storage.read(key: 'ao3_username');
    return username != null && username.isNotEmpty;
  }

  Future<void> saveSessionToken(String token) async {
    await _storage.write(key: 'ao3_session_token', value: token);
  }

  Future<String?> getSessionToken() async {
    return await _storage.read(key: 'ao3_session_token');
  }

  Future<void> clearSessionToken() async {
    await _storage.delete(key: 'ao3_session_token');
  }

  Future<void> saveString(String key, String value) async {
    await _storage.write(key: 'app_$key', value: value);
  }

  Future<String?> getString(String key) async {
    return await _storage.read(key: 'app_$key');
  }

  Future<void> removeString(String key) async {
    await _storage.delete(key: 'app_$key');
  }
}
