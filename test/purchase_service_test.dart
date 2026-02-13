import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:lens_vault/domain/entities/entitlement.dart';
import 'package:lens_vault/services/purchase_service.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

// Fake InAppPurchase that delegates to a fake platform
class FakeInAppPurchasePlatform extends Fake
    with MockPlatformInterfaceMixin
    implements InAppPurchasePlatform {
  final StreamController<List<PurchaseDetails>> purchaseController =
      StreamController<List<PurchaseDetails>>.broadcast();

  bool isAvailableReturn = true;
  List<ProductDetails> productsToReturn = [];
  bool buyNonConsumableCalled = false;
  bool restorePurchasesCalled = false;
  final List<String> completedPurchaseIds = [];

  @override
  Future<bool> isAvailable() async => isAvailableReturn;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    return ProductDetailsResponse(
      productDetails: productsToReturn,
      notFoundIDs: [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyNonConsumableCalled = true;
    return true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restorePurchasesCalled = true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completedPurchaseIds.add(purchase.productID);
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      purchaseController.stream;
}

// Fake InAppPurchase that doesn't touch platform channels
class FakeInAppPurchase implements InAppPurchase {
  final FakeInAppPurchasePlatform _platform;
  FakeInAppPurchase(this._platform);

  @override
  Future<bool> isAvailable() => _platform.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) =>
      _platform.queryProductDetails(ids);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      _platform.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<bool> buyConsumable(
          {required PurchaseParam purchaseParam, bool autoConsume = true}) =>
      _platform.buyConsumable(
          purchaseParam: purchaseParam, autoConsume: autoConsume);

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      _platform.completePurchase(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) =>
      _platform.restorePurchases(applicationUserName: applicationUserName);

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      _platform.purchaseStream;

  @override
  Future<String> countryCode() async => 'US';

  @override
  T getPlatformAddition<T extends InAppPurchasePlatformAddition?>() {
    throw UnimplementedError();
  }
}

// Fake FlutterSecureStorage backed by a Map
class FakeSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> _data = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _data[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value != null) {
      _data[key] = value;
    } else {
      _data.remove(key);
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _data.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeInAppPurchasePlatform fakePlatform;
  late FakeSecureStorage fakeStorage;
  late FakeInAppPurchase fakeIap;
  late PurchaseService service;

  setUp(() {
    fakePlatform = FakeInAppPurchasePlatform();
    InAppPurchasePlatform.instance = fakePlatform;
    fakeStorage = FakeSecureStorage();
    fakeIap = FakeInAppPurchase(fakePlatform);
    service = PurchaseService(
      iap: fakeIap,
      storage: fakeStorage,
    );
  });

  tearDown(() {
    service.dispose();
  });

  group('PurchaseService', () {
    test('initialize with no cached data starts as free', () async {
      await service.initialize();
      expect(service.currentTier, PurchaseTier.free);
      expect(service.isPremiumOrAbove, false);
    });

    test('initialize loads cached premium entitlement', () async {
      final expiry = DateTime.now().add(const Duration(days: 15));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'premium',
          'productId': 'premium_monthly',
          'expiry': expiry.toIso8601String(),
        }),
      );

      await service.initialize();
      expect(service.currentTier, PurchaseTier.premium);
      expect(service.isPremiumOrAbove, true);
    });

    test('initialize loads cached lifetime entitlement', () async {
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'lifetime',
          'productId': 'lifetime',
        }),
      );

      await service.initialize();
      expect(service.currentTier, PurchaseTier.lifetime);
      expect(service.isPremiumOrAbove, true);
    });

    test('initialize reverts expired subscription to free', () async {
      final expiry = DateTime.now().subtract(const Duration(days: 30));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'premium',
          'productId': 'premium_monthly',
          'expiry': expiry.toIso8601String(),
        }),
      );

      await service.initialize();
      expect(service.currentTier, PurchaseTier.free);
      expect(service.isPremiumOrAbove, false);
    });

    test('grace period keeps subscription active for 7 days', () async {
      final expiry = DateTime.now().subtract(const Duration(days: 3));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'premium',
          'productId': 'premium_monthly',
          'expiry': expiry.toIso8601String(),
        }),
      );

      await service.initialize();
      expect(service.currentTier, PurchaseTier.premium);
    });

    test('isPremiumOrAbove true for premium', () async {
      final expiry = DateTime.now().add(const Duration(days: 15));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'premium',
          'productId': 'premium_monthly',
          'expiry': expiry.toIso8601String(),
        }),
      );
      await service.initialize();
      expect(service.isPremiumOrAbove, true);
    });

    test('isPremiumOrAbove true for pro', () async {
      final expiry = DateTime.now().add(const Duration(days: 15));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'pro',
          'productId': 'pro_monthly',
          'expiry': expiry.toIso8601String(),
        }),
      );
      await service.initialize();
      expect(service.isPremiumOrAbove, true);
    });

    test('isPremiumOrAbove true for lifetime', () async {
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'lifetime',
          'productId': 'lifetime',
        }),
      );
      await service.initialize();
      expect(service.isPremiumOrAbove, true);
    });

    test('isPremiumOrAbove false for free', () async {
      await service.initialize();
      expect(service.isPremiumOrAbove, false);
    });

    test('queryProducts returns products when store available', () async {
      fakePlatform.productsToReturn = [
        ProductDetails(
          id: 'premium_monthly',
          title: 'Premium Monthly',
          description: 'Premium plan',
          price: '\$4.99',
          rawPrice: 4.99,
          currencyCode: 'USD',
        ),
      ];

      final products = await service.queryProducts();
      expect(products.length, 1);
      expect(products.first.id, 'premium_monthly');
    });

    test('queryProducts returns empty when store unavailable', () async {
      fakePlatform.isAvailableReturn = false;
      final products = await service.queryProducts();
      expect(products, isEmpty);
    });

    test('buyProduct calls buyNonConsumable', () async {
      final product = ProductDetails(
        id: 'lifetime',
        title: 'Lifetime',
        description: 'One-time purchase',
        price: '\$49.99',
        rawPrice: 49.99,
        currencyCode: 'USD',
      );

      await service.buyProduct(product);
      expect(fakePlatform.buyNonConsumableCalled, true);
    });

    test('restorePurchases delegates to IAP', () async {
      await service.restorePurchases();
      expect(fakePlatform.restorePurchasesCalled, true);
    });

    test('tierStream emits on initialization', () async {
      final tiers = <PurchaseTier>[];
      service.tierStream.listen(tiers.add);

      await service.initialize();
      await Future.delayed(Duration.zero);

      expect(tiers, contains(PurchaseTier.free));
    });

    test('clearEntitlement resets to free', () async {
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'lifetime',
          'productId': 'lifetime',
        }),
      );
      await service.initialize();
      expect(service.currentTier, PurchaseTier.lifetime);

      await service.clearEntitlement();
      expect(service.currentTier, PurchaseTier.free);
    });
  });

  group('Free Trial', () {
    test('hasUsedTrial returns false initially', () async {
      final result = await service.hasUsedTrial();
      expect(result, false);
    });

    test('startFreeTrial sets premium for 7 days', () async {
      final success = await service.startFreeTrial();
      expect(success, true);
      expect(service.currentTier, PurchaseTier.premium);
      expect(service.isOnTrial, true);
    });

    test('startFreeTrial cannot be used twice', () async {
      await service.startFreeTrial();
      final secondAttempt = await service.startFreeTrial();
      expect(secondAttempt, false);
    });

    test('hasUsedTrial returns true after trial started', () async {
      await service.startFreeTrial();
      final result = await service.hasUsedTrial();
      expect(result, true);
    });

    test('trial entitlement loads from cache', () async {
      await service.startFreeTrial();

      // Create a new service instance to test cache loading
      final service2 = PurchaseService(
        iap: fakeIap,
        storage: fakeStorage,
      );
      await service2.initialize();
      expect(service2.currentTier, PurchaseTier.premium);
      expect(service2.isOnTrial, true);
      service2.dispose();
    });

    test('expired trial reverts to free without grace period', () async {
      // Manually write an expired trial entitlement
      final expiry = DateTime.now().subtract(const Duration(days: 1));
      await fakeStorage.write(
        key: 'purchase_entitlement',
        value: jsonEncode({
          'tier': 'premium',
          'productId': 'free_trial',
          'expiry': expiry.toIso8601String(),
        }),
      );
      await fakeStorage.write(key: 'trial_started', value: 'yes');

      await service.initialize();
      expect(service.currentTier, PurchaseTier.free);
      expect(service.isOnTrial, false);
    });
  });
}
