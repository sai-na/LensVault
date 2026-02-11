import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/screens/results_screen.dart';

void main() {
  group('ResultsScreen', () {
    testWidgets('shows extracted text for single result', (tester) async {
      final result = ScanResult(
        id: '1',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Hello World from OCR',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(results: [result]),
        ),
      );

      expect(find.text('Scan Results'), findsOneWidget);
      expect(find.text('Extracted Text'), findsOneWidget);
      expect(find.text('Hello World from OCR'), findsOneWidget);
      expect(find.text('4 words extracted'), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsOneWidget);
    });

    testWidgets('shows no text message when empty', (tester) async {
      final result = ScanResult(
        id: '1',
        imagePath: '/tmp/test.jpg',
        extractedText: '',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(results: [result]),
        ),
      );

      expect(find.text('No text detected'), findsOneWidget);
      expect(find.text('0 words extracted'), findsOneWidget);
    });

    testWidgets('shows tabs for multiple results', (tester) async {
      final results = [
        ScanResult(
          id: '1',
          imagePath: '/tmp/page1.jpg',
          extractedText: 'Page one text',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
        ScanResult(
          id: '2',
          imagePath: '/tmp/page2.jpg',
          extractedText: 'Page two text',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ResultsScreen(results: results),
        ),
      );

      expect(find.text('Page 1'), findsOneWidget);
      expect(find.text('Page 2'), findsOneWidget);
      expect(find.text('6 words extracted'), findsOneWidget);
    });
  });
}
