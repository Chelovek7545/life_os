import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sync_plugin/sync_logic.dart';

class SecureSyncSecrets implements SyncSecretStore {
  SecureSyncSecrets({FlutterSecureStorage? storage, String? profile})
    : _key = profile == null ? _baseKey : '$_baseKey.$profile',
      _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
          );
  final FlutterSecureStorage _storage;
  static const _baseKey = 'life_os.sync.identity.v1';
  final String _key;

  Future<String?> readDeviceId() async {
    final value = await read();
    if (value == null) return null;
    final data = jsonDecode(value) as Map<String, dynamic>;
    if (data['version'] != 1) {
      throw const FormatException('Unknown credentials');
    }
    return data['deviceId'] as String;
  }

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}
