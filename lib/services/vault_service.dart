import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class VaultService {
  static const _pinKey = 'lens_vault_pin_hash';
  static const _biometricKey = 'lens_vault_biometric_enabled';
  static const _failedAttemptsKey = 'lens_vault_failed_attempts';
  static const _lockoutUntilKey = 'lens_vault_lockout_until';
  static const int maxAttempts = 5;

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  bool _isUnlocked = false;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;

  VaultService({
    FlutterSecureStorage? storage,
    LocalAuthentication? localAuth,
  })  : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        _localAuth = localAuth ?? LocalAuthentication();

  bool get isUnlocked => _isUnlocked;
  int get failedAttempts => _failedAttempts;

  /// Progressive lockout duration based on failed attempts
  Duration _getLockoutDuration() {
    if (_failedAttempts >= 20) return const Duration(minutes: 15);
    if (_failedAttempts >= 15) return const Duration(minutes: 5);
    if (_failedAttempts >= 10) return const Duration(minutes: 2);
    return const Duration(seconds: 30);
  }

  bool get isLockedOut {
    if (_lockoutUntil == null) return false;
    if (DateTime.now().isAfter(_lockoutUntil!)) {
      _lockoutUntil = null;
      return false;
    }
    return true;
  }

  Duration get lockoutRemaining {
    if (_lockoutUntil == null) return Duration.zero;
    final remaining = _lockoutUntil!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Load persisted lockout state on startup
  Future<void> loadLockoutState() async {
    final attemptsStr = await _storage.read(key: _failedAttemptsKey);
    if (attemptsStr != null) {
      _failedAttempts = int.tryParse(attemptsStr) ?? 0;
    }
    final lockoutStr = await _storage.read(key: _lockoutUntilKey);
    if (lockoutStr != null) {
      final ms = int.tryParse(lockoutStr);
      if (ms != null) {
        final lockoutTime = DateTime.fromMillisecondsSinceEpoch(ms);
        if (DateTime.now().isBefore(lockoutTime)) {
          _lockoutUntil = lockoutTime;
        } else {
          // Lockout expired, but keep failed attempts count
          await _storage.delete(key: _lockoutUntilKey);
        }
      }
    }
  }

  Future<void> _persistLockoutState() async {
    await _storage.write(
      key: _failedAttemptsKey,
      value: _failedAttempts.toString(),
    );
    if (_lockoutUntil != null) {
      await _storage.write(
        key: _lockoutUntilKey,
        value: _lockoutUntil!.millisecondsSinceEpoch.toString(),
      );
    } else {
      await _storage.delete(key: _lockoutUntilKey);
    }
  }

  Future<void> _clearLockoutState() async {
    _failedAttempts = 0;
    _lockoutUntil = null;
    await _storage.delete(key: _failedAttemptsKey);
    await _storage.delete(key: _lockoutUntilKey);
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    return sha256.convert(bytes).toString();
  }

  Future<bool> hasPin() async {
    final hash = await _storage.read(key: _pinKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final hash = _hashPin(pin);
    await _storage.write(key: _pinKey, value: hash);
  }

  Future<bool> verifyPin(String pin) async {
    if (isLockedOut) return false;

    final storedHash = await _storage.read(key: _pinKey);
    if (storedHash == null) return false;

    final inputHash = _hashPin(pin);
    if (inputHash == storedHash) {
      await _clearLockoutState();
      _isUnlocked = true;
      return true;
    }

    _failedAttempts++;
    if (_failedAttempts >= maxAttempts) {
      _lockoutUntil = DateTime.now().add(_getLockoutDuration());
    }
    await _persistLockoutState();
    return false;
  }

  Future<bool> changePin(String oldPin, String newPin) async {
    final valid = await verifyPin(oldPin);
    if (!valid) return false;
    await setPin(newPin);
    return true;
  }

  Future<void> clearPin() async {
    await _storage.delete(key: _pinKey);
    _isUnlocked = false;
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final canAuth = await _localAuth.canCheckBiometrics;
      if (!canAuth) return false;
      final available = await _localAuth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isBiometricEnabled() async {
    final value = await _storage.read(key: _biometricKey);
    return value == 'true';
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricKey, value: enabled.toString());
  }

  Future<bool> authenticateWithBiometric() async {
    if (isLockedOut) return false;

    try {
      final success = await _localAuth.authenticate(
        localizedReason: 'Authenticate to access your vault',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
      if (success) {
        _isUnlocked = true;
        await _clearLockoutState();
      }
      return success;
    } catch (_) {
      return false;
    }
  }

  void lock() {
    _isUnlocked = false;
  }

  void unlock() {
    _isUnlocked = true;
  }
}
