import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/clipboard_service.dart';
import 'package:lens_vault/services/image_encryption_service.dart';
import 'package:lens_vault/services/key_management_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Mock FlutterSecureStorage via method channel
  final Map<String, String> mockStore = {};

  setUp(() {
    mockStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        switch (call.method) {
          case 'read':
            final key = call.arguments['key'] as String;
            return mockStore[key];
          case 'write':
            final key = call.arguments['key'] as String;
            final value = call.arguments['value'] as String;
            mockStore[key] = value;
            return null;
          case 'delete':
            final key = call.arguments['key'] as String;
            mockStore.remove(key);
            return null;
          case 'containsKey':
            final key = call.arguments['key'] as String;
            return mockStore.containsKey(key);
          default:
            return null;
        }
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      null,
    );
    ClipboardService.cancelTimer();
  });

  group('KeyManagementService', () {
    late KeyManagementService service;

    setUp(() {
      service = KeyManagementService(
        storage: const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
    });

    test('getDatabaseKey generates and returns key', () async {
      final key = await service.getDatabaseKey();
      expect(key.length, 64); // 32 bytes as hex
      expect(RegExp(r'^[0-9a-f]+$').hasMatch(key), isTrue);
    });

    test('getDatabaseKey returns same key on second call', () async {
      final key1 = await service.getDatabaseKey();
      final key2 = await service.getDatabaseKey();
      expect(key1, key2);
    });

    test('getImageEncryptionKey generates separate key', () async {
      final dbKey = await service.getDatabaseKey();
      final imgKey = await service.getImageEncryptionKey();
      expect(imgKey.length, 64);
      expect(dbKey, isNot(equals(imgKey)));
    });

    test('getImageEncryptionKey returns same key on second call', () async {
      final key1 = await service.getImageEncryptionKey();
      final key2 = await service.getImageEncryptionKey();
      expect(key1, key2);
    });
  });

  group('ImageEncryptionService', () {
    late KeyManagementService keyService;
    late ImageEncryptionService encService;

    setUp(() {
      keyService = KeyManagementService(
        storage: const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
      encService = ImageEncryptionService(keyService);
    });

    test('encrypt and decrypt roundtrip produces same bytes', () async {
      final original = Uint8List.fromList(
        List.generate(256, (i) => i % 256),
      );

      // Create a temp file to encrypt
      final tempDir = Directory.systemTemp.createTempSync('enc_test_');
      final plainFile =
          File('${tempDir.path}/test_image.jpg');
      await plainFile.writeAsBytes(original);

      // Encrypt
      final encPath = await encService.encryptAndSave(
        original,
        '${tempDir.path}/test_image_enc',
      );
      expect(encPath.endsWith('.enc'), isTrue);

      // Verify encrypted file differs from original
      final encFile = File(encPath);
      final encBytes = await encFile.readAsBytes();
      expect(encBytes, isNot(equals(original)));
      expect(encBytes.length, greaterThan(original.length)); // IV + padding

      // Decrypt
      final decrypted = await encService.decryptImage(encPath);
      expect(decrypted, equals(original));

      // Cleanup
      tempDir.deleteSync(recursive: true);
    });

    test('encryptExistingFile deletes original', () async {
      final tempDir = Directory.systemTemp.createTempSync('enc_test2_');
      final plainPath = '${tempDir.path}/original.jpg';
      final plainFile = File(plainPath);
      await plainFile.writeAsBytes([1, 2, 3, 4, 5]);

      final encPath = await encService.encryptExistingFile(plainPath);
      expect(File(plainPath).existsSync(), isFalse);
      expect(File(encPath).existsSync(), isTrue);
      expect(encPath, '$plainPath.enc');

      // Cleanup
      tempDir.deleteSync(recursive: true);
    });

    test('isEncrypted checks extension', () {
      expect(ImageEncryptionService.isEncrypted('/path/to/file.enc'), isTrue);
      expect(
          ImageEncryptionService.isEncrypted('/path/to/file.jpg'), isFalse);
      expect(
          ImageEncryptionService.isEncrypted('/path/to/file.jpg.enc'), isTrue);
    });
  });

  group('ClipboardService', () {
    String? lastClipboardText;

    setUp(() {
      lastClipboardText = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map;
            lastClipboardText = args['text'] as String?;
            return null;
          }
          if (call.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': lastClipboardText};
          }
          return null;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('copyWithAutoClear returns message', () async {
      final msg = await ClipboardService.copyWithAutoClear('test text');
      expect(msg, contains('Copied'));
      expect(msg, contains('30'));
    });

    test('copyWithAutoClear sets clipboard data', () async {
      await ClipboardService.copyWithAutoClear('hello world');
      expect(lastClipboardText, 'hello world');
    });

    test('auto-clear clears clipboard after delay', () async {
      await ClipboardService.copyWithAutoClear(
        'secret',
        delay: const Duration(milliseconds: 100),
      );

      expect(lastClipboardText, 'secret');

      // Wait for clear
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(lastClipboardText, isEmpty);
    });

    test('new copy cancels previous timer', () async {
      await ClipboardService.copyWithAutoClear(
        'first',
        delay: const Duration(milliseconds: 100),
      );
      await ClipboardService.copyWithAutoClear(
        'second',
        delay: const Duration(milliseconds: 500),
      );

      // After 200ms, "first" timer would have fired but was cancelled
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(lastClipboardText, 'second');
    });
  });
}
