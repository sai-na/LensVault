import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const kThemeMode = 'theme_mode';
  static const kVibrationEnabled = 'vibration_enabled';
  static const kPdfMargin = 'pdf_margin';

  Future<ThemeMode> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(kThemeMode) ?? 'system';
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    };
    await prefs.setString(kThemeMode, value);
  }

  Future<bool> getVibrationEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(kVibrationEnabled) ?? true;
  }

  Future<void> setVibrationEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kVibrationEnabled, enabled);
  }

  Future<int> getPdfMargin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(kPdfMargin) ?? 24;
  }

  Future<void> setPdfMargin(int margin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(kPdfMargin, margin);
  }
}
