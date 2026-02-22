import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

enum VaultAuthMode { setup, verify, changePin }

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
  bool _isVerifyingOld = true; // For changePin mode
  Timer? _lockoutTimer;
  final _pinController = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadState();
    _pinController.addListener(_onPinChanged);
  }

  Future<void> _loadState() async {
    final vault = ref.read(vaultServiceProvider);
    await vault.loadLockoutState();
    if (vault.isLockedOut) {
      _startLockoutTimer();
    }
    if (widget.mode == VaultAuthMode.verify) {
      _tryBiometric();
    }
    // For changePin, start in verify-old-PIN phase
    _isVerifyingOld = widget.mode == VaultAuthMode.changePin;
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _pinController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onPinChanged() {
    final vault = ref.read(vaultServiceProvider);
    if (vault.isLockedOut) {
      _pinController.clear();
      return;
    }
    final text = _pinController.text;
    if (text.length <= 4) {
      setState(() {
        _pin = text;
        _error = null;
      });
      if (text.length == 4) {
        _submit();
      }
    } else {
      _pinController.text = text.substring(0, 4);
      _pinController.selection = const TextSelection.collapsed(offset: 4);
    }
  }

  void _resetPin() {
    _pinController.clear();
    _focusNode.requestFocus();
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
    } else if (mounted) {
      // Delay to let biometric dialog fully dismiss before requesting keyboard
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      _focusNode.unfocus();
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
      _focusNode.requestFocus();
    }
  }

  Future<void> _submit() async {
    if (_pin.length < 4) return;

    final vault = ref.read(vaultServiceProvider);

    // Change PIN: verify old PIN first
    if (widget.mode == VaultAuthMode.changePin && _isVerifyingOld) {
      final success = await vault.verifyPin(_pin);
      if (success) {
        setState(() => _isVerifyingOld = false);
        _resetPin();
      } else {
        setState(() => _error = 'Wrong PIN');
        _resetPin();
      }
      return;
    }

    // Setup or changePin (new PIN phase)
    if (widget.mode == VaultAuthMode.setup ||
        (widget.mode == VaultAuthMode.changePin && !_isVerifyingOld)) {
      if (!_isConfirming) {
        setState(() {
          _firstPin = _pin;
          _isConfirming = true;
        });
        _resetPin();
        return;
      }

      // Confirming
      if (_pin == _firstPin) {
        await vault.setPin(_pin);
        vault.unlock();
        if (!mounted) return;

        if (widget.mode == VaultAuthMode.changePin) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PIN changed successfully')),
          );
          Navigator.pop(context, true);
          return;
        }

        // Setup mode: offer biometric
        await _offerBiometric(vault);
        if (!mounted) return;
        ref.read(vaultStateProvider.notifier).state = true;
        Navigator.pop(context, true);
      } else {
        setState(() {
          _firstPin = null;
          _isConfirming = false;
          _error = 'PINs do not match. Try again.';
        });
        _resetPin();
      }
      return;
    }

    // Verify mode
    if (vault.isLockedOut) {
      _startLockoutTimer();
      setState(() {
        _error =
            'Too many attempts. Wait ${vault.lockoutRemaining.inSeconds}s';
      });
      _resetPin();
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
            : 'Wrong PIN (${vault.failedAttempts}/$maxAttempts attempts)';
      });
      _resetPin();
    }
  }

  static const int maxAttempts = 5;

  Future<void> _offerBiometric(dynamic vault) async {
    final bioAvailable = await vault.isBiometricAvailable();
    if (!bioAvailable || !mounted) return;

    final enable = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.fingerprint, size: 48),
        title: const Text('Enable Fingerprint?'),
        content: const Text(
          'Use fingerprint to unlock your vault instead of PIN.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enable'),
          ),
        ],
      ),
    );

    if (enable == true) {
      await vault.setBiometricEnabled(true);
    }
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    _focusNode.unfocus();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final vault = ref.read(vaultServiceProvider);
      if (!vault.isLockedOut) {
        timer.cancel();
        setState(() => _error = null);
        _focusNode.requestFocus();
      } else {
        setState(() {
          _error =
              'Too many attempts. Wait ${vault.lockoutRemaining.inSeconds}s';
        });
      }
    });
  }

  String get _title {
    if (widget.mode == VaultAuthMode.changePin) {
      if (_isVerifyingOld) return 'Current PIN';
      return _isConfirming ? 'Confirm New PIN' : 'New PIN';
    }
    if (widget.mode == VaultAuthMode.setup) {
      return _isConfirming ? 'Confirm PIN' : 'Create PIN';
    }
    return 'Enter PIN';
  }

  String get _subtitle {
    if (widget.mode == VaultAuthMode.changePin) {
      if (_isVerifyingOld) return 'Enter your current PIN to continue';
      return _isConfirming
          ? 'Re-enter your new PIN to confirm'
          : 'Choose a 4-digit PIN';
    }
    if (widget.mode == VaultAuthMode.setup) {
      return _isConfirming
          ? 'Re-enter your PIN to confirm'
          : 'Choose a 4-digit PIN for your vault';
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
      body: GestureDetector(
        onTap: () => _focusNode.requestFocus(),
        behavior: HitTestBehavior.opaque,
        child: SafeArea(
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
              children: List.generate(4, (index) {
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

            // Hidden text field to trigger system keyboard
            SizedBox(
              width: 0,
              height: 0,
              child: TextField(
                controller: _pinController,
                focusNode: _focusNode,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
              ),
            ),

            if (widget.mode == VaultAuthMode.verify) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: _tryBiometric,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Use Fingerprint'),
              ),
            ],

            const Spacer(flex: 2),
          ],
        ),
      ),
    ),
    );
  }
}
