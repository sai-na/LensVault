import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/material.dart';

class DocumentScannerService {
  /// Launches the native document scanner with edge detection and
  /// perspective correction. Returns a list of scanned image paths,
  /// or an empty list if the user cancels.
  Future<List<String>> scanDocument({
    int maxPages = 100,
  }) async {
    try {
      final images = await CunningDocumentScanner.getPictures(
        noOfPages: maxPages,
        isGalleryImportAllowed: true,
      );
      return images ?? [];
    } catch (e) {
      debugPrint('Document scanner error: $e');
      return [];
    }
  }
}
