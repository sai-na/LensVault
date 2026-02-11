import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/document_scanner_service.dart';

void main() {
  group('DocumentScannerService', () {
    late DocumentScannerService service;

    setUp(() {
      service = DocumentScannerService();
    });

    test('service can be instantiated', () {
      expect(service, isNotNull);
    });

    test('scanDocument returns empty list on error (no native platform)', () async {
      // In test environment, the native scanner is unavailable,
      // so it should return an empty list gracefully
      final result = await service.scanDocument();
      expect(result, isA<List<String>>());
      expect(result, isEmpty);
    });
  });
}
