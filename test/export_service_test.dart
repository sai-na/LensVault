import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ExportService exportService;
  late Directory tempDir;

  setUpAll(() {
    // Mock path_provider
    tempDir = Directory.systemTemp.createTempSync('export_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        if (methodCall.method == 'getTemporaryDirectory') {
          return tempDir.path;
        }
        return null;
      },
    );
  });

  setUp(() {
    exportService = ExportService();
  });

  tearDownAll(() {
    tempDir.deleteSync(recursive: true);
  });

  group('ExportService', () {
    test('can be instantiated', () {
      expect(exportService, isNotNull);
    });

    test('PdfExportMode has all expected values', () {
      expect(PdfExportMode.values, hasLength(4));
      expect(PdfExportMode.values, contains(PdfExportMode.searchable));
      expect(PdfExportMode.values, contains(PdfExportMode.imagesOnly));
      expect(PdfExportMode.values, contains(PdfExportMode.textOnly));
      expect(PdfExportMode.values, contains(PdfExportMode.both));
    });

    test('exportScanResultsAsPdf creates PDF file for empty results', () async {
      final path = await exportService.exportScanResultsAsPdf([]);
      expect(File(path).existsSync(), isTrue);
      expect(path.endsWith('.pdf'), isTrue);
    });

    test('exportScanResultsAsPdf uses custom fileName', () async {
      final path = await exportService.exportScanResultsAsPdf(
        [],
        fileName: 'my-test-export',
      );
      expect(path.contains('my-test-export'), isTrue);
    });

    test('exportScanResultsAsPdf creates PDF for text-only scans', () async {
      final results = [
        ScanResult(
          id: '1',
          imagePath: '/nonexistent/image.jpg',
          extractedText: 'Hello world this is a test document.',
          textBlocks: [],
          createdAt: DateTime.now(),
        ),
      ];

      final path = await exportService.exportScanResultsAsPdf(
        results,
        mode: PdfExportMode.textOnly,
      );
      final file = File(path);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(0));
    });

    test('exportScanResultsAsPdf searchable mode falls back for missing image',
        () async {
      final results = [
        ScanResult(
          id: '1',
          imagePath: '/nonexistent/image.jpg',
          extractedText: 'Test text for searchable PDF',
          textBlocks: [
            const OcrTextBlock(
              text: 'Test text',
              left: 0.1,
              top: 0.1,
              width: 0.5,
              height: 0.05,
            ),
          ],
          createdAt: DateTime.now(),
        ),
      ];

      // Searchable mode with missing image falls back to text-only
      final path = await exportService.exportScanResultsAsPdf(
        results,
        mode: PdfExportMode.searchable,
      );
      final file = File(path);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(0));
    });

    test('exportScanResultsAsPdf handles multi-page text results', () async {
      final results = List.generate(
        3,
        (i) => ScanResult(
          id: '$i',
          imagePath: '/nonexistent/image$i.jpg',
          extractedText: 'Page ${i + 1} text content',
          textBlocks: [],
          createdAt: DateTime.now(),
        ),
      );

      final path = await exportService.exportScanResultsAsPdf(
        results,
        mode: PdfExportMode.textOnly,
      );
      final file = File(path);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(0));
    });

    test('searchable mode with no blocks adds OCR text page', () async {
      final results = [
        ScanResult(
          id: '1',
          imagePath: '/nonexistent/image.jpg',
          extractedText: 'Full page OCR text without positioned blocks',
          textBlocks: [], // No positioned blocks
          createdAt: DateTime.now(),
        ),
      ];

      final path = await exportService.exportScanResultsAsPdf(
        results,
        mode: PdfExportMode.searchable,
      );
      final file = File(path);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(0));
    });
  });
}
