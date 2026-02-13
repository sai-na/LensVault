import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lens_vault/domain/entities/entitlement.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';
import 'package:lens_vault/presentation/screens/premium_upgrade_screen.dart';
import 'package:lens_vault/services/purchase_service.dart';

class FakePurchaseService extends Fake implements PurchaseService {
  @override
  PurchaseTier get currentTier => PurchaseTier.free;

  @override
  bool get isPremiumOrAbove => false;

  @override
  Stream<PurchaseTier> get tierStream => const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<List<ProductDetails>> queryProducts() async => [];

  @override
  Future<void> restorePurchases() async {}

  @override
  Future<bool> hasUsedTrial() async => false;

  @override
  Future<bool> startFreeTrial() async => true;

  @override
  bool get isOnTrial => false;

  @override
  void dispose() {}
}

void main() {
  late FakePurchaseService fakeService;

  setUp(() {
    fakeService = FakePurchaseService();
  });

  Widget createTestWidget() {
    return ProviderScope(
      overrides: [
        purchaseServiceProvider.overrideWithValue(fakeService),
        premiumTierProvider.overrideWith((_) => const Stream.empty()),
        isPremiumProvider.overrideWithValue(false),
      ],
      child: const MaterialApp(
        home: PremiumUpgradeScreen(),
      ),
    );
  }

  group('PremiumUpgradeScreen', () {
    testWidgets('shows hero section with title', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Go Premium'), findsOneWidget);
      expect(
        find.text('Unlock the full LensVault experience'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.workspace_premium), findsOneWidget);
    });

    testWidgets('shows feature comparison table', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('feature_table')), findsOneWidget);
      expect(find.text('Feature'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Premium'), findsOneWidget);
      expect(find.text('Pro'), findsOneWidget);
      expect(find.text('Document scanning'), findsOneWidget);
      expect(find.text('Ad-free experience'), findsOneWidget);
    });

    testWidgets('shows purchase button disabled initially', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('purchase_button')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('shows restore button', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Already purchased? Restore'), findsOneWidget);
    });

    testWidgets('shows legal text', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.textContaining('Subscriptions auto-renew'),
        findsOneWidget,
      );
    });

    testWidgets('shows store unavailable when no products', (tester) async {
      await tester.pumpWidget(createTestWidget());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    });
  });
}
