import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdService {
  // Test ad unit IDs — replace with real IDs before Play Store launch
  static const String _bannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _interstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  static const String _scanCountKey = 'ad_scan_count';
  static const int _interstitialInterval = 5;

  BannerAd? _bannerAd;
  InterstitialAd? _interstitialAd;
  bool _isBannerLoaded = false;
  bool _isInterstitialLoaded = false;

  /// Premium users don't see ads. Placeholder for Task 20.
  bool isPremium = false;

  bool get isBannerLoaded => _isBannerLoaded;

  /// Initialize the Mobile Ads SDK.
  static Future<void> initialize() async {
    await MobileAds.instance.initialize();
  }

  /// Loads a banner ad. Returns the BannerAd when loaded.
  void loadBannerAd({required void Function() onLoaded}) {
    if (isPremium) return;

    _bannerAd = BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          _isBannerLoaded = true;
          onLoaded();
        },
        onAdFailedToLoad: (ad, error) {
          _isBannerLoaded = false;
          ad.dispose();
          _bannerAd = null;
        },
      ),
    )..load();
  }

  /// Returns the current banner ad widget, or null.
  BannerAd? get bannerAd => _isBannerLoaded ? _bannerAd : null;

  /// Loads an interstitial ad for later display.
  void loadInterstitialAd() {
    if (isPremium) return;

    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoaded = true;
        },
        onAdFailedToLoad: (error) {
          _isInterstitialLoaded = false;
          _interstitialAd = null;
        },
      ),
    );
  }

  /// Shows the interstitial ad if one is loaded, then preloads the next.
  void _showInterstitialIfReady() {
    if (!_isInterstitialLoaded || _interstitialAd == null) return;

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialLoaded = false;
        loadInterstitialAd(); // Preload next
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialLoaded = false;
        loadInterstitialAd();
      },
    );

    _interstitialAd!.show();
  }

  /// Call after each scan save. Shows interstitial every [_interstitialInterval] scans.
  Future<bool> incrementScanCount() async {
    if (isPremium) return false;

    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt(_scanCountKey) ?? 0) + 1;
    await prefs.setInt(_scanCountKey, count);

    if (count % _interstitialInterval == 0) {
      _showInterstitialIfReady();
      return true;
    }
    return false;
  }

  /// Gets the current scan count (for testing).
  Future<int> getScanCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_scanCountKey) ?? 0;
  }

  void dispose() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
    _isBannerLoaded = false;
    _isInterstitialLoaded = false;
  }
}
