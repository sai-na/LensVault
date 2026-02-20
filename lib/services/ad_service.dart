import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdService {
  static const String _bannerAdUnitId =
      'ca-app-pub-2567625525706955/9710285007';
  static const String _interstitialAdUnitId =
      'ca-app-pub-2567625525706955/4018974624';
  static const String _appOpenAdUnitId =
      'ca-app-pub-2567625525706955/8624833423';

  static const String _scanCountKey = 'ad_scan_count';
  static const int _interstitialInterval = 5;

  BannerAd? _bannerAd;
  InterstitialAd? _interstitialAd;
  AppOpenAd? _appOpenAd;
  bool _isBannerLoaded = false;
  bool _isInterstitialLoaded = false;
  bool _isAppOpenLoaded = false;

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

  /// Loads an app open ad for display when the app resumes.
  void loadAppOpenAd() {
    if (isPremium) return;

    AppOpenAd.load(
      adUnitId: _appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          _isAppOpenLoaded = true;
        },
        onAdFailedToLoad: (error) {
          _isAppOpenLoaded = false;
          _appOpenAd = null;
        },
      ),
    );
  }

  /// Shows app open ad when app comes to foreground.
  void showAppOpenAd() {
    if (isPremium || !_isAppOpenLoaded || _appOpenAd == null) return;

    _appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _appOpenAd = null;
        _isAppOpenLoaded = false;
        loadAppOpenAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _appOpenAd = null;
        _isAppOpenLoaded = false;
        loadAppOpenAd();
      },
    );

    _appOpenAd!.show();
  }

  void dispose() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
    _appOpenAd?.dispose();
    _appOpenAd = null;
    _isBannerLoaded = false;
    _isInterstitialLoaded = false;
    _isAppOpenLoaded = false;
  }
}
