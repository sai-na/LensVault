import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:lens_vault/services/barcode_service.dart';

void main() {
  group('BarcodeResult', () {
    test('formatName returns correct name for QR code', () {
      const result = BarcodeResult(
        rawValue: 'test',
        type: BarcodeType.text,
        format: BarcodeFormat.qrCode,
      );
      expect(result.formatName, 'QR Code');
    });

    test('formatName returns correct name for EAN-13', () {
      const result = BarcodeResult(
        rawValue: '1234567890123',
        type: BarcodeType.product,
        format: BarcodeFormat.ean13,
      );
      expect(result.formatName, 'EAN-13');
    });

    test('formatName returns correct name for Code 128', () {
      const result = BarcodeResult(
        rawValue: 'ABC123',
        type: BarcodeType.text,
        format: BarcodeFormat.code128,
      );
      expect(result.formatName, 'Code 128');
    });

    test('typeName returns URL for url type', () {
      const result = BarcodeResult(
        rawValue: 'https://example.com',
        type: BarcodeType.url,
        format: BarcodeFormat.qrCode,
        url: 'https://example.com',
      );
      expect(result.typeName, 'URL');
    });

    test('typeName returns Phone for phone type', () {
      const result = BarcodeResult(
        rawValue: 'tel:+15551234567',
        type: BarcodeType.phone,
        format: BarcodeFormat.qrCode,
        phone: '+15551234567',
      );
      expect(result.typeName, 'Phone');
    });

    test('typeName returns Email for email type', () {
      const result = BarcodeResult(
        rawValue: 'mailto:test@example.com',
        type: BarcodeType.email,
        format: BarcodeFormat.qrCode,
        email: 'test@example.com',
      );
      expect(result.typeName, 'Email');
    });

    test('typeName returns Wi-Fi for wifi type', () {
      const result = BarcodeResult(
        rawValue: 'WIFI:S:MyNetwork;P:password123;T:WPA;;',
        type: BarcodeType.wifi,
        format: BarcodeFormat.qrCode,
        wifiSsid: 'MyNetwork',
        wifiPassword: 'password123',
        wifiEncryption: 'WPA',
      );
      expect(result.typeName, 'Wi-Fi');
      expect(result.wifiSsid, 'MyNetwork');
      expect(result.wifiPassword, 'password123');
    });

    test('typeName returns Text for unknown type', () {
      const result = BarcodeResult(
        rawValue: 'some text',
        type: BarcodeType.text,
        format: BarcodeFormat.qrCode,
      );
      expect(result.typeName, 'Text');
    });
  });

  group('BarcodeService', () {
    test('can be instantiated', () {
      final service = BarcodeService();
      expect(service, isNotNull);
    });

    test('scanImage returns empty list for nonexistent file', () async {
      final service = BarcodeService();
      final results = await service.scanImage('/nonexistent/image.jpg');
      expect(results, isEmpty);
    });
  });
}
