import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lens_vault/services/usage_limiter.dart';

void main() {
  group('UsageLimiter', () {
    late UsageLimiter limiter;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      limiter = UsageLimiter();
    });

    test('canScan returns true when under limit', () async {
      final result = await limiter.canScan(isPremium: false);
      expect(result, true);
    });

    test('canScan returns true for premium regardless of count', () async {
      // Exhaust free limit
      for (var i = 0; i < 30; i++) {
        await limiter.incrementScan();
      }
      final result = await limiter.canScan(isPremium: true);
      expect(result, true);
    });

    test('canScan returns false at daily limit', () async {
      for (var i = 0; i < 30; i++) {
        await limiter.incrementScan();
      }
      final result = await limiter.canScan(isPremium: false);
      expect(result, false);
    });

    test('remainingScans returns correct count', () async {
      await limiter.incrementScan();
      await limiter.incrementScan();
      await limiter.incrementScan();

      final remaining = await limiter.remainingScans(isPremium: false);
      expect(remaining, 27);
    });

    test('remainingScans returns -1 for premium', () async {
      final remaining = await limiter.remainingScans(isPremium: true);
      expect(remaining, -1);
    });

    test('remainingScans never goes below 0', () async {
      for (var i = 0; i < 35; i++) {
        await limiter.incrementScan();
      }
      final remaining = await limiter.remainingScans(isPremium: false);
      expect(remaining, 0);
    });

    test('incrementScan increases daily count', () async {
      await limiter.incrementScan();
      await limiter.incrementScan();

      final count = await limiter.getDailyScanCount();
      expect(count, 2);
    });

    test('daily reset when date changes', () async {
      // Set yesterday's date and some scans
      final prefs = await SharedPreferences.getInstance();
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final dateStr =
          '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      await prefs.setString('free_scan_date', dateStr);
      await prefs.setInt('free_scan_count', 25);

      // Should reset on next check
      final canScan = await limiter.canScan(isPremium: false);
      expect(canScan, true);

      final count = await limiter.getDailyScanCount();
      expect(count, 0);
    });

    test('dailyScanLimit is 30', () {
      expect(UsageLimiter.dailyScanLimit, 30);
    });
  });
}
