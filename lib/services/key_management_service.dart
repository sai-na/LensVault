import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class KeyManagementService {
  static const _keyName = 'lens_vault_db_key';
  final FlutterSecureStorage _storage;

  KeyManagementService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  Future<String> getDatabaseKey() async {
    var key = await _storage.read(key: _keyName);
    if (key == null) {
      key = _generateKey();
      await _storage.write(key: _keyName, value: key);
    }
    return key;
  }

  String _generateKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
