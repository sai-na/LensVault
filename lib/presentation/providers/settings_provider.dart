import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/services/settings_service.dart';

final settingsServiceProvider = Provider<SettingsService>(
  (ref) => SettingsService(),
);

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
final vibrationEnabledProvider = StateProvider<bool>((ref) => true);
final pdfMarginProvider = StateProvider<int>((ref) => 24);

/// Initialize all settings providers from SharedPreferences.
/// Call this in main() before runApp.
Future<void> initializeSettings(WidgetRef ref) async {
  final service = ref.read(settingsServiceProvider);
  ref.read(themeModeProvider.notifier).state = await service.getThemeMode();
  ref.read(vibrationEnabledProvider.notifier).state =
      await service.getVibrationEnabled();
  ref.read(pdfMarginProvider.notifier).state = await service.getPdfMargin();
}

/// Helper to trigger haptic feedback based on settings.
void triggerFeedback(WidgetRef ref, {bool heavy = false}) {
  if (ref.read(vibrationEnabledProvider)) {
    if (heavy) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }
}
