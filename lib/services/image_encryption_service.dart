import 'dart:io';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:lens_vault/services/key_management_service.dart';

class ImageEncryptionService {
  final KeyManagementService _keyService;
  enc.Key? _cachedKey;

  ImageEncryptionService(this._keyService);

  Future<enc.Key> _getKey() async {
    if (_cachedKey != null) return _cachedKey!;
    final hexKey = await _keyService.getImageEncryptionKey();
    final bytes = List<int>.generate(
      hexKey.length ~/ 2,
      (i) => int.parse(hexKey.substring(i * 2, i * 2 + 2), radix: 16),
    );
    _cachedKey = enc.Key(Uint8List.fromList(bytes));
    return _cachedKey!;
  }

  Future<String> encryptAndSave(Uint8List imageBytes, String outputPath) async {
    final key = await _getKey();
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(imageBytes, iv: iv);

    final encPath = '$outputPath.enc';
    final file = File(encPath);
    // Prepend IV (16 bytes) to ciphertext
    final combined = Uint8List(16 + encrypted.bytes.length);
    combined.setRange(0, 16, iv.bytes);
    combined.setRange(16, combined.length, encrypted.bytes);
    await file.writeAsBytes(combined);

    return encPath;
  }

  Future<Uint8List> decryptImage(String encPath) async {
    final key = await _getKey();
    final file = File(encPath);
    final data = await file.readAsBytes();

    // First 16 bytes are IV
    final iv = enc.IV(Uint8List.fromList(data.sublist(0, 16)));
    final ciphertext = enc.Encrypted(Uint8List.fromList(data.sublist(16)));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final decrypted = encrypter.decryptBytes(ciphertext, iv: iv);

    return Uint8List.fromList(decrypted);
  }

  Future<String> encryptExistingFile(String plainPath) async {
    final file = File(plainPath);
    final bytes = await file.readAsBytes();
    final encPath = await encryptAndSave(bytes, plainPath);
    await file.delete();
    return encPath;
  }

  static bool isEncrypted(String path) => path.endsWith('.enc');
}
