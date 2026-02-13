import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lens_vault/domain/entities/entitlement.dart';

class PurchaseService {
  static const String premiumMonthly = 'premium_monthly';
  static const String premiumYearly = 'premium_yearly';
  static const String proMonthly = 'pro_monthly';
  static const String lifetime = 'lifetime';

  static const Set<String> subscriptionIds = {
    premiumMonthly,
    premiumYearly,
    proMonthly,
  };

  static const Set<String> allProductIds = {
    premiumMonthly,
    premiumYearly,
    proMonthly,
    lifetime,
  };

  static const String _entitlementKey = 'purchase_entitlement';
  static const String _trialKey = 'trial_started';
  static const Duration _gracePeriod = Duration(days: 7);
  static const Duration _trialDuration = Duration(days: 7);

  final InAppPurchase _iap;
  final FlutterSecureStorage _storage;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  final StreamController<PurchaseTier> _tierController =
      StreamController<PurchaseTier>.broadcast();
  Stream<PurchaseTier> get tierStream => _tierController.stream;

  PurchaseTier _currentTier = PurchaseTier.free;
  PurchaseTier get currentTier => _currentTier;

  String? _currentProductId;
  String? get currentProductId => _currentProductId;

  bool get isPremiumOrAbove =>
      _currentTier == PurchaseTier.premium ||
      _currentTier == PurchaseTier.pro ||
      _currentTier == PurchaseTier.lifetime;

  bool get isOnTrial => _currentProductId == 'free_trial';

  PurchaseService({
    InAppPurchase? iap,
    FlutterSecureStorage? storage,
  })  : _iap = iap ?? InAppPurchase.instance,
        _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  Future<void> initialize() async {
    await _loadCachedEntitlement();

    final available = await _iap.isAvailable();
    if (available) {
      _subscription = _iap.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (_) {},
      );
    }
  }

  Future<List<ProductDetails>> queryProducts() async {
    final available = await _iap.isAvailable();
    if (!available) return [];

    final response = await _iap.queryProductDetails(allProductIds);
    return response.productDetails;
  }

  Future<void> buyProduct(ProductDetails product) async {
    final purchaseParam = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> restorePurchases() async {
    await _iap.restorePurchases();
  }

  void _handlePurchaseUpdates(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _verifyAndPersist(purchase);
          if (purchase.pendingCompletePurchase) {
            _iap.completePurchase(purchase);
          }
        case PurchaseStatus.pending:
          break;
        case PurchaseStatus.error:
        case PurchaseStatus.canceled:
          break;
      }
    }
  }

  Future<void> _verifyAndPersist(PurchaseDetails purchase) async {
    final verificationData =
        purchase.verificationData.localVerificationData;
    if (verificationData.isEmpty) return;

    final tier = _tierForProductId(purchase.productID);
    if (tier == PurchaseTier.free) return;

    DateTime? expiry;
    if (purchase.productID != lifetime) {
      final duration = purchase.productID == premiumYearly
          ? const Duration(days: 365)
          : const Duration(days: 30);
      expiry = DateTime.now().add(duration);
    }

    final data = {
      'tier': tier.name,
      'productId': purchase.productID,
      if (expiry != null) 'expiry': expiry.toIso8601String(),
    };

    await _storage.write(key: _entitlementKey, value: jsonEncode(data));

    _currentTier = tier;
    _currentProductId = purchase.productID;
    _tierController.add(tier);
  }

  Future<void> _loadCachedEntitlement() async {
    final raw = await _storage.read(key: _entitlementKey);
    if (raw == null) {
      _currentTier = PurchaseTier.free;
      _tierController.add(PurchaseTier.free);
      return;
    }

    final data = jsonDecode(raw) as Map<String, dynamic>;
    final tierName = data['tier'] as String;
    final tier = PurchaseTier.values.firstWhere(
      (t) => t.name == tierName,
      orElse: () => PurchaseTier.free,
    );

    final productId = data['productId'] as String?;

    if (tier == PurchaseTier.lifetime) {
      _currentTier = PurchaseTier.lifetime;
      _currentProductId = productId;
      _tierController.add(PurchaseTier.lifetime);
      return;
    }

    final expiryStr = data['expiry'] as String?;
    if (expiryStr != null) {
      final expiry = DateTime.parse(expiryStr);
      // No grace period for trials
      final effectiveExpiry = productId == 'free_trial'
          ? expiry
          : expiry.add(_gracePeriod);

      if (effectiveExpiry.isAfter(DateTime.now())) {
        _currentTier = tier;
        _currentProductId = productId;
        _tierController.add(tier);
        return;
      }
    }

    _currentTier = PurchaseTier.free;
    _currentProductId = null;
    _tierController.add(PurchaseTier.free);
  }

  PurchaseTier _tierForProductId(String productId) {
    switch (productId) {
      case premiumMonthly:
      case premiumYearly:
        return PurchaseTier.premium;
      case proMonthly:
        return PurchaseTier.pro;
      case lifetime:
        return PurchaseTier.lifetime;
      default:
        return PurchaseTier.free;
    }
  }

  Future<bool> hasUsedTrial() async {
    final val = await _storage.read(key: _trialKey);
    return val != null;
  }

  Future<bool> startFreeTrial() async {
    if (await hasUsedTrial()) return false;

    final expiry = DateTime.now().add(_trialDuration);
    final data = {
      'tier': PurchaseTier.premium.name,
      'productId': 'free_trial',
      'expiry': expiry.toIso8601String(),
    };

    await _storage.write(key: _entitlementKey, value: jsonEncode(data));
    await _storage.write(
      key: _trialKey,
      value: DateTime.now().toIso8601String(),
    );

    _currentTier = PurchaseTier.premium;
    _currentProductId = 'free_trial';
    _tierController.add(PurchaseTier.premium);
    return true;
  }

  Future<void> clearEntitlement() async {
    await _storage.delete(key: _entitlementKey);
    _currentTier = PurchaseTier.free;
    _currentProductId = null;
    _tierController.add(PurchaseTier.free);
  }

  void dispose() {
    _subscription?.cancel();
    _tierController.close();
  }
}
