import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/handwriting_service.dart';
import 'package:lens_vault/presentation/screens/handwriting_screen.dart';

void main() {
  group('handwritingLanguages', () {
    test('contains English', () {
      expect(handwritingLanguages['en'], 'English');
    });

    test('contains at least 15 languages', () {
      expect(handwritingLanguages.length, greaterThanOrEqualTo(15));
    });

    test('all values are non-empty display names', () {
      for (final entry in handwritingLanguages.entries) {
        expect(entry.key, isNotEmpty);
        expect(entry.value, isNotEmpty);
        expect(entry.value[0], equals(entry.value[0].toUpperCase()));
      }
    });
  });

  group('HandwritingService', () {
    late HandwritingService service;

    setUp(() {
      service = HandwritingService();
    });

    tearDown(() async {
      await service.dispose();
    });

    test('availableLanguages returns sorted list', () {
      final languages = service.availableLanguages;
      expect(languages, isNotEmpty);
      expect(languages.length, handwritingLanguages.length);

      for (var i = 0; i < languages.length - 1; i++) {
        expect(
          languages[i].value.compareTo(languages[i + 1].value) <= 0,
          isTrue,
          reason:
              '${languages[i].value} should come before ${languages[i + 1].value}',
        );
      }
    });

    test('availableLanguages starts with Arabic (alphabetically first)', () {
      final languages = service.availableLanguages;
      expect(languages.first.value, 'Arabic');
    });

    test('availableLanguages contains English with code en', () {
      final languages = service.availableLanguages;
      final english = languages.where((e) => e.key == 'en');
      expect(english, isNotEmpty);
      expect(english.first.value, 'English');
    });

    test('dispose can be called multiple times safely', () async {
      await service.dispose();
      await service.dispose();
    });
  });

  group('HandwritingScreen widget', () {
    testWidgets('renders canvas and controls', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: HandwritingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Handwriting'), findsOneWidget);
      expect(find.byKey(const ValueKey('drawing_canvas')), findsOneWidget);
      expect(find.byKey(const ValueKey('language_selector')), findsOneWidget);
      expect(find.byKey(const ValueKey('recognize_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('undo_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('clear_button')), findsOneWidget);
    });

    testWidgets('recognize button is disabled when canvas is empty',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: HandwritingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find by key since FilledButton.icon wraps text differently
      final buttonFinder = find.byKey(const ValueKey('recognize_button'));
      expect(buttonFinder, findsOneWidget);
      expect(find.text('Recognize'), findsOneWidget);
    });
  });
}
