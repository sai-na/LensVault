import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

class OcrService {
  TextRecognizer? _recognizer;

  TextRecognizer get _textRecognizer {
    _recognizer ??= TextRecognizer();
    return _recognizer!;
  }

  /// Processes an image and extracts text using ML Kit on-device OCR.
  Future<ScanResult> processImage(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognized = await _textRecognizer.processImage(inputImage);

    final textBlocks = recognized.blocks.map((block) {
      final rect = block.boundingBox;
      return OcrTextBlock(
        text: block.text,
        left: rect.left,
        top: rect.top,
        width: rect.width,
        height: rect.height,
      );
    }).toList();

    final fullText = recognized.blocks.map((b) => b.text).join('\n');

    return ScanResult(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      imagePath: imagePath,
      extractedText: fullText,
      textBlocks: textBlocks,
      createdAt: DateTime.now(),
    );
  }

  /// Releases resources. Call when done processing.
  Future<void> dispose() async {
    try {
      await _recognizer?.close();
      _recognizer = null;
    } catch (e) {
      debugPrint('OCR dispose error: $e');
    }
  }
}
