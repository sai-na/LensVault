import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/vault_service.dart';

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
  });

  group('VaultService PIN', () {
    late VaultService service;

    setUp(() {
      service = VaultService(
        storage: const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
    });

    test('hasPin returns false initially', () async {
      expect(await service.hasPin(), isFalse);
    });

    test('setPin stores hash and hasPin returns true', () async {
      await service.setPin('1234');
      expect(await service.hasPin(), isTrue);
    });

    test('verifyPin succeeds with correct PIN', () async {
      await service.setPin('1234');
      final result = await service.verifyPin('1234');
      expect(result, isTrue);
      expect(service.isUnlocked, isTrue);
    });

    test('verifyPin fails with wrong PIN', () async {
      await service.setPin('1234');
      final result = await service.verifyPin('5678');
      expect(result, isFalse);
      expect(service.isUnlocked, isFalse);
    });

    test('failed attempts increment', () async {
      await service.setPin('1234');
      expect(service.failedAttempts, 0);

      await service.verifyPin('0000');
      expect(service.failedAttempts, 1);

      await service.verifyPin('1111');
      expect(service.failedAttempts, 2);
    });

    test('lockout after max attempts', () async {
      await service.setPin('1234');

      for (var i = 0; i < VaultService.maxAttempts; i++) {
        await service.verifyPin('0000');
      }

      expect(service.isLockedOut, isTrue);
      expect(service.lockoutRemaining.inSeconds, greaterThan(0));

      // Even correct PIN fails during lockout
      final result = await service.verifyPin('1234');
      expect(result, isFalse);
    });

    test('successful verify resets failed attempts', () async {
      await service.setPin('1234');

      await service.verifyPin('0000');
      await service.verifyPin('1111');
      expect(service.failedAttempts, 2);

      await service.verifyPin('1234');
      expect(service.failedAttempts, 0);
      expect(service.isLockedOut, isFalse);
    });

    test('clearPin removes stored PIN', () async {
      await service.setPin('1234');
      expect(await service.hasPin(), isTrue);

      await service.clearPin();
      expect(await service.hasPin(), isFalse);
    });

    test('lock and unlock change state', () {
      expect(service.isUnlocked, isFalse);
      service.unlock();
      expect(service.isUnlocked, isTrue);
      service.lock();
      expect(service.isUnlocked, isFalse);
    });
  });

  group('VaultService biometric', () {
    late VaultService service;

    setUp(() {
      service = VaultService(
        storage: const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
    });

    test('biometric is disabled by default', () async {
      expect(await service.isBiometricEnabled(), isFalse);
    });

    test('setBiometricEnabled persists value', () async {
      await service.setBiometricEnabled(true);
      expect(await service.isBiometricEnabled(), isTrue);

      await service.setBiometricEnabled(false);
      expect(await service.isBiometricEnabled(), isFalse);
    });
  });
}
