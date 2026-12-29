import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where API keys live: the phone's keystore, never in a backup.
class SecretStore {
  const SecretStore();
  static const _storage = FlutterSecureStorage();

  /// Null when missing or unreadable, so a bad restore costs a key to re-enter
  /// and not the app starting.
  Future<String?> read(String name) async {
    try {
      return await _storage.read(key: name);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String name, String value) => value.isEmpty
      ? _storage.delete(key: name)
      : _storage.write(key: name, value: value);
}
