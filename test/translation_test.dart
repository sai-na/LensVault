import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:lens_vault/services/translation_service.dart';

void main() {
  group('translateLanguageName', () {
    test('returns correct name for English', () {
      expect(translateLanguageName(TranslateLanguage.english), 'English');
    });

    test('returns correct name for Spanish', () {
      expect(translateLanguageName(TranslateLanguage.spanish), 'Spanish');
    });

    test('returns correct name for Chinese', () {
      expect(translateLanguageName(TranslateLanguage.chinese), 'Chinese');
    });

    test('returns correct name for Hindi', () {
      expect(translateLanguageName(TranslateLanguage.hindi), 'Hindi');
    });

    test('returns correct name for Arabic', () {
      expect(translateLanguageName(TranslateLanguage.arabic), 'Arabic');
    });

    test('covers all TranslateLanguage values', () {
      // Ensure every enum value has a name mapping (no exceptions thrown)
      for (final lang in TranslateLanguage.values) {
        final name = translateLanguageName(lang);
        expect(name, isNotEmpty);
        // Names should start with uppercase
        expect(name[0], equals(name[0].toUpperCase()));
      }
    });
  });

  group('TranslationService', () {
    late TranslationService service;

    setUp(() {
      service = TranslationService();
    });

    tearDown(() async {
      await service.dispose();
    });

    test('availableLanguages returns all languages sorted', () {
      final languages = service.availableLanguages;

      expect(languages, isNotEmpty);
      expect(languages.length, TranslateLanguage.values.length);

      // Verify sorted alphabetically by display name
      for (var i = 0; i < languages.length - 1; i++) {
        final nameA = translateLanguageName(languages[i]);
        final nameB = translateLanguageName(languages[i + 1]);
        expect(
          nameA.compareTo(nameB) <= 0,
          isTrue,
          reason: '$nameA should come before $nameB',
        );
      }
    });

    test('availableLanguages contains English and Spanish', () {
      final languages = service.availableLanguages;
      expect(languages, contains(TranslateLanguage.english));
      expect(languages, contains(TranslateLanguage.spanish));
    });

    test('availableLanguages starts with Afrikaans (alphabetically first)', () {
      final languages = service.availableLanguages;
      expect(
        translateLanguageName(languages.first),
        'Afrikaans',
      );
    });

    test('availableLanguages ends with Welsh (alphabetically last)', () {
      final languages = service.availableLanguages;
      expect(
        translateLanguageName(languages.last),
        'Welsh',
      );
    });

    test('dispose can be called multiple times safely', () async {
      await service.dispose();
      await service.dispose(); // Should not throw
    });
  });
}
