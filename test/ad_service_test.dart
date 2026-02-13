import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lens_vault/services/ad_service.dart';

void main() {
  group('AdService', () {
    late AdService adService;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      adService = AdService();
    });

    tearDown(() {
      adService.dispose();
    });

    test('initial scan count is 0', () async {
      final count = await adService.getScanCount();
      expect(count, 0);
    });

    test('incrementScanCount increments counter', () async {
      await adService.incrementScanCount();
      await adService.incrementScanCount();
      await adService.incrementScanCount();

      final count = await adService.getScanCount();
      expect(count, 3);
    });

    test('incrementScanCount returns true at interstitial interval', () async {
      // Scans 1-4 should not trigger
      for (var i = 0; i < 4; i++) {
        final triggered = await adService.incrementScanCount();
        expect(triggered, false, reason: 'Scan ${i + 1} should not trigger');
      }

      // Scan 5 should trigger (multiple of 5)
      final triggered = await adService.incrementScanCount();
      expect(triggered, true, reason: 'Scan 5 should trigger interstitial');
    });

    test('incrementScanCount triggers again at 10', () async {
      for (var i = 0; i < 9; i++) {
        await adService.incrementScanCount();
      }
      final triggered = await adService.incrementScanCount();
      expect(triggered, true, reason: 'Scan 10 should trigger interstitial');
    });

    test('isPremium skips incrementScanCount', () async {
      adService.isPremium = true;
      final triggered = await adService.incrementScanCount();
      expect(triggered, false);

      final count = await adService.getScanCount();
      expect(count, 0, reason: 'Premium users should not increment count');
    });

    test('isPremium prevents banner ad loading', () {
      adService.isPremium = true;
      adService.loadBannerAd(onLoaded: () {});
      expect(adService.bannerAd, isNull);
      expect(adService.isBannerLoaded, false);
    });

    test('isPremium prevents interstitial ad loading', () {
      adService.isPremium = true;
      adService.loadInterstitialAd();
      // No crash — just returns early
    });

    test('dispose resets ad state', () {
      adService.dispose();
      expect(adService.bannerAd, isNull);
      expect(adService.isBannerLoaded, false);
    });
  });
}
