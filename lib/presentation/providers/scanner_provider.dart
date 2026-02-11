import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/services/document_scanner_service.dart';

final documentScannerServiceProvider = Provider<DocumentScannerService>(
  (ref) => DocumentScannerService(),
);
