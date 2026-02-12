import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

enum VaultAuthMode { setup, verify }

class VaultAuthScreen extends ConsumerStatefulWidget {
  final VaultAuthMode mode;

  const VaultAuthScreen({super.key, required this.mode});

  @override
  ConsumerState<VaultAuthScreen> createState() => _VaultAuthScreenState();
}

class _VaultAuthScreenState extends ConsumerState<VaultAuthScreen> {
  String _pin = '';
  String? _firstPin; // For setup confirmation
  String? _error;
  bool _isConfirming = false;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    if (widget.mode == VaultAuthMode.verify) {
      _tryBiometric();
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final vault = ref.read(vaultServiceProvider);
    final bioEnabled = await vault.isBiometricEnabled();
    if (!bioEnabled) return;
    final bioAvailable = await vault.isBiometricAvailable();
    if (!bioAvailable) return;

    final success = await vault.authenticateWithBiometric();
    if (success && mounted) {
      ref.read(vaultStateProvider.notifier).state = true;
      Navigator.pop(context, true);
    }
  }

  void _onDigit(int digit) {
    if (_pin.length >= 6) return;
    setState(() {
      _pin += digit.toString();
      _error = null;
    });

    if (_pin.length >= 4) {
      // Auto-submit at 4+ digits on a short delay for UX
      Future.delayed(const Duration(milliseconds: 200), _submit);
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_pin.length < 4) return;

    final vault = ref.read(vaultServiceProvider);

    if (widget.mode == VaultAuthMode.setup) {
      if (!_isConfirming) {
        setState(() {
          _firstPin = _pin;
          _pin = '';
          _isConfirming = true;
        });
        return;
      }

      // Confirming
      if (_pin == _firstPin) {
        await vault.setPin(_pin);
        vault.unlock();
        if (mounted) {
          ref.read(vaultStateProvider.notifier).state = true;
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _pin = '';
          _firstPin = null;
          _isConfirming = false;
          _error = 'PINs do not match. Try again.';
        });
      }
      return;
    }

    // Verify mode
    if (vault.isLockedOut) {
      _startLockoutTimer();
      setState(() {
        _error =
            'Too many attempts. Wait ${vault.lockoutRemaining.inSeconds}s';
        _pin = '';
      });
      return;
    }

    final success = await vault.verifyPin(_pin);
    if (success) {
      if (mounted) {
        ref.read(vaultStateProvider.notifier).state = true;
        Navigator.pop(context, true);
      }
    } else {
      if (vault.isLockedOut) {
        _startLockoutTimer();
      }
      setState(() {
        _error = vault.isLockedOut
            ? 'Too many attempts. Wait ${vault.lockoutRemaining.inSeconds}s'
            : 'Wrong PIN (${vault.failedAttempts}/${5} attempts)';
        _pin = '';
      });
    }
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final vault = ref.read(vaultServiceProvider);
      if (!vault.isLockedOut) {
        timer.cancel();
        setState(() => _error = null);
      } else {
        setState(() {
          _error =
              'Too many attempts. Wait ${vault.lockoutRemaining.inSeconds}s';
        });
      }
    });
  }

  String get _title {
    if (widget.mode == VaultAuthMode.setup) {
      return _isConfirming ? 'Confirm PIN' : 'Create PIN';
    }
    return 'Enter PIN';
  }

  String get _subtitle {
    if (widget.mode == VaultAuthMode.setup) {
      return _isConfirming
          ? 'Re-enter your PIN to confirm'
          : 'Choose a 4-6 digit PIN for your vault';
    }
    return 'Enter your PIN to unlock the vault';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 1),

            // Lock icon
            Icon(
              Icons.lock,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              _subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // PIN dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(6, (index) {
                final filled = index < _pin.length;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Container(
                    key: ValueKey('pin_dot_$index'),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: theme.colorScheme.outline,
                        width: 2,
                      ),
                    ),
                  ),
                );
              }),
            ),

            // Error
            const SizedBox(height: 16),
            SizedBox(
              height: 20,
              child: _error != null
                  ? Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    )
                  : null,
            ),

            const Spacer(flex: 1),

            // Numpad
            _Numpad(
              key: const ValueKey('numpad'),
              onDigit: _onDigit,
              onBackspace: _onBackspace,
              onBiometric: widget.mode == VaultAuthMode.verify
                  ? _tryBiometric
                  : null,
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _Numpad extends StatelessWidget {
  final ValueChanged<int> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;

  const _Numpad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: Column(
        children: [
          _buildRow([1, 2, 3]),
          _buildRow([4, 5, 6]),
          _buildRow([7, 8, 9]),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildSpecialButton(
                onBiometric != null
                    ? IconButton(
                        key: const ValueKey('biometric_button'),
                        icon: const Icon(Icons.fingerprint),
                        iconSize: 28,
                        onPressed: onBiometric,
                      )
                    : const SizedBox(width: 64),
              ),
              _buildDigitButton(0),
              _buildSpecialButton(
                IconButton(
                  key: const ValueKey('backspace_button'),
                  icon: const Icon(Icons.backspace_outlined),
                  iconSize: 24,
                  onPressed: onBackspace,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(List<int> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map(_buildDigitButton).toList(),
    );
  }

  Widget _buildDigitButton(int digit) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        width: 64,
        height: 64,
        child: TextButton(
          key: ValueKey('digit_$digit'),
          onPressed: () => onDigit(digit),
          style: TextButton.styleFrom(
            shape: const CircleBorder(),
          ),
          child: Text(
            '$digit',
            style: const TextStyle(fontSize: 24),
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialButton(Widget child) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        width: 64,
        height: 64,
        child: Center(child: child),
      ),
    );
  }
}
