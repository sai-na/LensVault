import 'package:shared_preferences/shared_preferences.dart';

class UsageLimiter {
  static const String _scanCountKey = 'free_scan_count';
  static const String _scanDateKey = 'free_scan_date';
  static const int dailyScanLimit = 30;

  Future<bool> canScan({required bool isPremium}) async {
    if (isPremium) return true;
    await _resetIfNewDay();
    final count = await getDailyScanCount();
    return count < dailyScanLimit;
  }

  Future<int> remainingScans({required bool isPremium}) async {
    if (isPremium) return -1; // unlimited
    await _resetIfNewDay();
    final count = await getDailyScanCount();
    return (dailyScanLimit - count).clamp(0, dailyScanLimit);
  }

  Future<void> incrementScan() async {
    await _resetIfNewDay();
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_scanCountKey) ?? 0;
    await prefs.setInt(_scanCountKey, count + 1);
  }

  Future<int> getDailyScanCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_scanCountKey) ?? 0;
  }

  Future<void> _resetIfNewDay() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayString();
    final storedDate = prefs.getString(_scanDateKey);

    if (storedDate != today) {
      await prefs.setInt(_scanCountKey, 0);
      await prefs.setString(_scanDateKey, today);
    }
  }

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}
