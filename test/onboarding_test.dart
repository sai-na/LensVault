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

      expect(find.text('Scan Anything'), findsOneWidget);
      expect(
        find.text(
          'Capture and digitize documents, receipts, business cards, and more with your camera.',
        ),
        findsOneWidget,
      );
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('swiping shows second slide', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      // Swipe left to go to page 2
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      expect(find.text('Stay Organized'), findsOneWidget);
      expect(
        find.text(
          'Create folders, add tags, and use full-text search to find your scans instantly.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('swiping to last page shows Get Started button',
        (tester) async {
      await tester.pumpWidget(buildOnboarding());

      // Swipe to page 2
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      // Swipe to page 3
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      expect(find.text('Your Privacy, Guaranteed'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
    });

    testWidgets('dot indicators update on page change', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      // Find animated containers (dot indicators)
      final dots = find.byType(AnimatedContainer);
      expect(dots, findsNWidgets(3));

      // Swipe to page 2
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      // Dots should still be 3
      expect(find.byType(AnimatedContainer), findsNWidgets(3));
    });

    testWidgets('Next button advances to next page', (tester) async {
      await tester.pumpWidget(buildOnboarding());

      expect(find.text('Scan Anything'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Stay Organized'), findsOneWidget);
    });

    testWidgets('onboarding key constant is correct', (tester) async {
      expect(OnboardingScreen.onboardingCompleteKey, 'onboarding_complete');
    });
  });
}
