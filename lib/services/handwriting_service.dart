import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';

/// Display name for each supported handwriting language.
const Map<String, String> handwritingLanguages = {
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'it': 'Italian',
  'pt': 'Portuguese',
  'nl-NL': 'Dutch',
  'ru': 'Russian',
  'ja': 'Japanese',
  'ko': 'Korean',
  'zh-Hani': 'Chinese',
  'ar': 'Arabic',
  'hi': 'Hindi',
  'th': 'Thai',
  'vi': 'Vietnamese',
  'pl': 'Polish',
  'tr': 'Turkish',
  'sv': 'Swedish',
};

class HandwritingService {
  final _modelManager = DigitalInkRecognizerModelManager();
  DigitalInkRecognizer? _recognizer;
  String? _currentLanguage;

  /// Available languages sorted by display name.
  List<MapEntry<String, String>> get availableLanguages {
    final entries = handwritingLanguages.entries.toList();
    entries.sort((a, b) => a.value.compareTo(b.value));
    return entries;
  }

  Future<bool> isModelDownloaded(String languageCode) async {
    try {
      return await _modelManager.isModelDownloaded(languageCode);
    } catch (_) {
      return false;
    }
  }

  Future<bool> downloadModel(String languageCode) async {
    try {
      return await _modelManager.downloadModel(languageCode);
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteModel(String languageCode) async {
    try {
      return await _modelManager.deleteModel(languageCode);
    } catch (_) {
      return false;
    }
  }

  /// Recognize handwriting from ink strokes.
  /// Returns list of candidates sorted by confidence.
  Future<List<RecognitionCandidate>> recognize(
    List<Stroke> strokes,
    String languageCode, {
    WritingArea? writingArea,
  }) async {
    if (strokes.isEmpty) return [];

    final ink = Ink();
    ink.strokes = List.from(strokes);

    // Reuse recognizer if same language
    if (_recognizer == null || _currentLanguage != languageCode) {
      await _recognizer?.close();
      _recognizer = DigitalInkRecognizer(languageCode: languageCode);
      _currentLanguage = languageCode;
    }

    final context = writingArea != null
        ? DigitalInkRecognitionContext(writingArea: writingArea)
        : null;

    return _recognizer!.recognize(ink, context: context);
  }

  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
