import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/services/barcode_service.dart';
import 'package:lens_vault/services/document_scanner_service.dart';
import 'package:lens_vault/services/image_edit_service.dart';
import 'package:lens_vault/services/ocr_service.dart';

final documentScannerServiceProvider = Provider<DocumentScannerService>(
  (ref) => DocumentScannerService(),
);

final imageEditServiceProvider = Provider<ImageEditService>(
  (ref) => ImageEditService(),
);

final ocrServiceProvider = Provider<OcrService>((ref) {
  final service = OcrService();
  ref.onDispose(() => service.dispose());
  return service;
});

final barcodeServiceProvider = Provider<BarcodeService>((ref) {
  final service = BarcodeService();
  ref.onDispose(() => service.dispose());
  return service;
});
