import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  group('ScanResult', () {
    test('creates with required fields', () {
      final result = ScanResult(
        id: '123',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Hello World',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      expect(result.id, '123');
      expect(result.imagePath, '/tmp/test.jpg');
      expect(result.extractedText, 'Hello World');
      expect(result.scanType, ScanType.document);
      expect(result.hasText, isTrue);
      expect(result.wordCount, 2);
    });

    test('hasText returns false for empty text', () {
      final result = ScanResult(
        id: '1',
        imagePath: '/tmp/test.jpg',
        extractedText: '',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      expect(result.hasText, isFalse);
      expect(result.wordCount, 0);
    });

    test('wordCount handles multi-line text', () {
      final result = ScanResult(
        id: '1',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Line one\nLine two\nLine three',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      expect(result.wordCount, 6);
    });

    test('supports different scan types', () {
      final receipt = ScanResult(
        id: '1',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Total: \$10',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
        scanType: ScanType.receipt,
      );

      expect(receipt.scanType, ScanType.receipt);
    });
  });

  group('OcrTextBlock', () {
    test('creates with position data', () {
      const block = OcrTextBlock(
        text: 'Hello',
        left: 10,
        top: 20,
        width: 100,
        height: 30,
      );

      expect(block.text, 'Hello');
      expect(block.left, 10);
      expect(block.top, 20);
      expect(block.width, 100);
      expect(block.height, 30);
    });
  });
}
