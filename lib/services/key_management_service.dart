import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class KeyManagementService {
  static const _dbKeyName = 'lens_vault_db_key';
  static const _imageKeyName = 'lens_vault_image_key';
  final FlutterSecureStorage _storage;

  KeyManagementService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  Future<String> getDatabaseKey() async {
    return _getOrCreateKey(_dbKeyName);
  }

  Future<String> getImageEncryptionKey() async {
    return _getOrCreateKey(_imageKeyName);
  }

  Future<String> _getOrCreateKey(String keyName) async {
    var key = await _storage.read(key: keyName);
    if (key == null) {
      key = _generateKey();
      await _storage.write(key: keyName, value: key);
    }
    return key;
  }

  String _generateKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
