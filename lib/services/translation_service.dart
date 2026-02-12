import 'package:google_mlkit_translation/google_mlkit_translation.dart';

/// Display name for each TranslateLanguage.
String translateLanguageName(TranslateLanguage lang) {
  return switch (lang) {
    TranslateLanguage.afrikaans => 'Afrikaans',
    TranslateLanguage.albanian => 'Albanian',
    TranslateLanguage.arabic => 'Arabic',
    TranslateLanguage.belarusian => 'Belarusian',
    TranslateLanguage.bengali => 'Bengali',
    TranslateLanguage.bulgarian => 'Bulgarian',
    TranslateLanguage.catalan => 'Catalan',
    TranslateLanguage.chinese => 'Chinese',
    TranslateLanguage.croatian => 'Croatian',
    TranslateLanguage.czech => 'Czech',
    TranslateLanguage.danish => 'Danish',
    TranslateLanguage.dutch => 'Dutch',
    TranslateLanguage.english => 'English',
    TranslateLanguage.esperanto => 'Esperanto',
    TranslateLanguage.estonian => 'Estonian',
    TranslateLanguage.finnish => 'Finnish',
    TranslateLanguage.french => 'French',
    TranslateLanguage.galician => 'Galician',
    TranslateLanguage.georgian => 'Georgian',
    TranslateLanguage.german => 'German',
    TranslateLanguage.greek => 'Greek',
    TranslateLanguage.gujarati => 'Gujarati',
    TranslateLanguage.haitian => 'Haitian',
    TranslateLanguage.hebrew => 'Hebrew',
    TranslateLanguage.hindi => 'Hindi',
    TranslateLanguage.hungarian => 'Hungarian',
    TranslateLanguage.icelandic => 'Icelandic',
    TranslateLanguage.indonesian => 'Indonesian',
    TranslateLanguage.irish => 'Irish',
    TranslateLanguage.italian => 'Italian',
    TranslateLanguage.japanese => 'Japanese',
    TranslateLanguage.kannada => 'Kannada',
    TranslateLanguage.korean => 'Korean',
    TranslateLanguage.latvian => 'Latvian',
    TranslateLanguage.lithuanian => 'Lithuanian',
    TranslateLanguage.macedonian => 'Macedonian',
    TranslateLanguage.malay => 'Malay',
    TranslateLanguage.maltese => 'Maltese',
    TranslateLanguage.marathi => 'Marathi',
    TranslateLanguage.norwegian => 'Norwegian',
    TranslateLanguage.persian => 'Persian',
    TranslateLanguage.polish => 'Polish',
    TranslateLanguage.portuguese => 'Portuguese',
    TranslateLanguage.romanian => 'Romanian',
    TranslateLanguage.russian => 'Russian',
    TranslateLanguage.slovak => 'Slovak',
    TranslateLanguage.slovenian => 'Slovenian',
    TranslateLanguage.spanish => 'Spanish',
    TranslateLanguage.swahili => 'Swahili',
    TranslateLanguage.swedish => 'Swedish',
    TranslateLanguage.tagalog => 'Tagalog',
    TranslateLanguage.tamil => 'Tamil',
    TranslateLanguage.telugu => 'Telugu',
    TranslateLanguage.thai => 'Thai',
    TranslateLanguage.turkish => 'Turkish',
    TranslateLanguage.ukrainian => 'Ukrainian',
    TranslateLanguage.urdu => 'Urdu',
    TranslateLanguage.vietnamese => 'Vietnamese',
    TranslateLanguage.welsh => 'Welsh',
  };
}

class TranslationService {
  final _modelManager = OnDeviceTranslatorModelManager();
  OnDeviceTranslator? _translator;
  TranslateLanguage? _currentSource;
  TranslateLanguage? _currentTarget;

  /// All available languages sorted by name.
  List<TranslateLanguage> get availableLanguages {
    final langs = List<TranslateLanguage>.from(TranslateLanguage.values);
    langs.sort(
        (a, b) => translateLanguageName(a).compareTo(translateLanguageName(b)));
    return langs;
  }

  /// Check if a language model is downloaded.
  Future<bool> isModelDownloaded(TranslateLanguage language) async {
    try {
      return await _modelManager
          .isModelDownloaded(language.bcpCode);
    } catch (_) {
      return false;
    }
  }

  /// Download a language model.
  Future<bool> downloadModel(TranslateLanguage language) async {
    try {
      return await _modelManager
          .downloadModel(language.bcpCode);
    } catch (_) {
      return false;
    }
  }

  /// Delete a downloaded language model.
  Future<bool> deleteModel(TranslateLanguage language) async {
    try {
      return await _modelManager
          .deleteModel(language.bcpCode);
    } catch (_) {
      return false;
    }
  }

  /// Translate text from source to target language.
  /// Both language models must be downloaded first.
  Future<String> translate(
    String text,
    TranslateLanguage source,
    TranslateLanguage target,
  ) async {
    if (text.trim().isEmpty) return '';

    // Reuse translator if same language pair
    if (_translator == null ||
        _currentSource != source ||
        _currentTarget != target) {
      await _translator?.close();
      _translator = OnDeviceTranslator(
        sourceLanguage: source,
        targetLanguage: target,
      );
      _currentSource = source;
      _currentTarget = target;
    }

    return _translator!.translateText(text);
  }

  Future<void> dispose() async {
    await _translator?.close();
    _translator = null;
  }
}
