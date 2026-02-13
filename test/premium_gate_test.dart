import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';
import 'package:lens_vault/presentation/widgets/premium_gate.dart';

void main() {
  group('PremiumGate', () {
    testWidgets('shows child for premium users', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isPremiumProvider.overrideWithValue(true),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: PremiumGate(
                featureName: 'Test Feature',
                child: Text('Premium Content'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Premium Content'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
    });

    testWidgets('shows lock overlay for free users', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isPremiumProvider.overrideWithValue(false),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 200,
                width: 200,
                child: PremiumGate(
                  featureName: 'Test Feature',
                  child: Text('Premium Content'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.text('Unlock Test Feature'), findsOneWidget);
      expect(find.text('Upgrade'), findsOneWidget);
    });

    testWidgets('shows generic text when no feature name', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isPremiumProvider.overrideWithValue(false),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 200,
                width: 200,
                child: PremiumGate(
                  child: Text('Content'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Premium Feature'), findsOneWidget);
    });
  });
}
