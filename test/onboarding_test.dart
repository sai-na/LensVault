import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildOnboarding() {
    return const MaterialApp(
      home: OnboardingScreen(),
    );
  }

  group('OnboardingScreen', () {
    testWidgets('renders first slide with correct content', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      expect(find.text('Welcome to LensVault'), findsOneWidget);
      expect(
        find.textContaining('Everything stays on your device'),
        findsOneWidget,
      );
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('swiping shows second slide', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      expect(find.text('Scan Documents, Receipts & Cards'), findsOneWidget);
    });

    testWidgets('swiping to last page shows Get Started and hides Skip',
        (tester) async {
      await tester.pumpWidget(buildOnboarding());

      // Swipe through all 7 slides to the last one
      for (int i = 0; i < 6; i++) {
        await tester.drag(find.byType(PageView), const Offset(-400, 0));
        await tester.pumpAndSettle();
      }

      expect(find.text('100% Private & Offline'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('dot indicators match slide count', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      final dots = find.byType(AnimatedContainer);
      expect(dots, findsNWidgets(7));
    });

    testWidgets('Next button advances to next page', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      expect(find.text('Welcome to LensVault'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Scan Documents, Receipts & Cards'), findsOneWidget);
    });

    testWidgets('onboarding key constant is correct', (tester) async {
      expect(OnboardingScreen.onboardingCompleteKey, 'onboarding_complete');
    });
  });
}
