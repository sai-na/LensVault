import 'dart:io';
import 'dart:typed_data';

import 'package:lens_vault/domain/entities/detected_table.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/image_encryption_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum PdfExportMode { imagesOnly, textOnly, both, searchable }

class ExportService {
  final ImageEncryptionService? _encryptionService;

  ExportService({ImageEncryptionService? encryptionService})
      : _encryptionService = encryptionService;

  /// Read image bytes, decrypting if needed.
  Future<Uint8List?> _readImageBytes(String imagePath) async {
    if (ImageEncryptionService.isEncrypted(imagePath)) {
      if (_encryptionService == null) return null;
      return _encryptionService.decryptImage(imagePath);
    }
    final file = File(imagePath);
    if (!file.existsSync()) return null;
    return file.readAsBytes();
  }
  /// Export a Project as PDF (existing functionality).
  Future<String> exportAsPdf(Project project, PdfExportMode mode) async {
    final pdf = pw.Document(
      author: 'LensVault',
      title: project.name,
      creator: 'LensVault',
    );

    for (final scan in project.scans) {
      await _addPage(pdf, scan, mode);
    }

    if (project.scans.isEmpty) {
      pdf.addPage(pw.Page(
        build: (context) => pw.Center(
          child: pw.Text('No scans in this project'),
        ),
      ));
    }

    final dir = await getTemporaryDirectory();
    final sanitizedName =
        project.name.replaceAll(RegExp(r'[^\w\s-]'), '').trim();
    final file = File('${dir.path}/$sanitizedName.pdf');
    await file.writeAsBytes(await pdf.save());
    return file.path;
  }

  /// Export a list of ScanResults directly as PDF.
  Future<String> exportScanResultsAsPdf(
    List<ScanResult> results, {
    PdfExportMode mode = PdfExportMode.searchable,
    String? fileName,
    double margin = 24,
  }) async {
    final pdf = pw.Document(
      author: 'LensVault',
      title: fileName ?? 'Scan Export',
      creator: 'LensVault',
    );

    for (final scan in results) {
      await _addPage(pdf, scan, mode, margin: margin);
    }

    if (results.isEmpty) {
      pdf.addPage(pw.Page(
        build: (context) => pw.Center(
          child: pw.Text('No scans to export'),
        ),
      ));
    }

    final dir = await getTemporaryDirectory();
    final name = (fileName ?? 'scan_${DateTime.now().millisecondsSinceEpoch}')
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim();
    final file = File('${dir.path}/$name.pdf');
    await file.writeAsBytes(await pdf.save());
    return file.path;
  }

  /// Export project as plain text.
  Future<String> exportAsTxt(Project project) async {
    final buffer = StringBuffer();
    buffer.writeln('Project: ${project.name}');
    buffer.writeln('Exported: ${DateTime.now().toIso8601String()}');
    buffer.writeln('=' * 40);
    buffer.writeln();

    for (var i = 0; i < project.scans.length; i++) {
      if (project.scans.length > 1) {
        buffer.writeln('--- Page ${i + 1} ---');
      }
      buffer.writeln(project.scans[i].extractedText);
      buffer.writeln();
    }

    final dir = await getTemporaryDirectory();
    final sanitizedName =
        project.name.replaceAll(RegExp(r'[^\w\s-]'), '').trim();
    final file = File('${dir.path}/$sanitizedName.txt');
    await file.writeAsString(buffer.toString());
    return file.path;
  }

  /// Export a DetectedTable as CSV file.
  Future<String> exportAsCsv(DetectedTable table, {String? fileName}) async {
    final csv = table.toCsv();
    final dir = await getTemporaryDirectory();
    final name = (fileName ?? 'table_${DateTime.now().millisecondsSinceEpoch}')
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim();
    final file = File('${dir.path}/$name.csv');
    await file.writeAsString(csv);
    return file.path;
  }

  /// Export a DetectedTable as CSV and save to Downloads folder.
  Future<String> exportCsvToDownloads(DetectedTable table, {String? fileName}) async {
    final csv = table.toCsv();
    final name = (fileName ?? 'table_${DateTime.now().millisecondsSinceEpoch}')
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim();

    // Android Downloads directory
    final downloadsDir = Directory('/storage/emulated/0/Download');
    if (!await downloadsDir.exists()) {
      // Fallback to temp
      return exportAsCsv(table, fileName: fileName);
    }

    final file = File('${downloadsDir.path}/$name.csv');
    await file.writeAsString(csv);
    return file.path;
  }

  Future<void> _addPage(pw.Document pdf, ScanResult scan, PdfExportMode mode, {double margin = 24}) async {
    switch (mode) {
      case PdfExportMode.imagesOnly:
        await _addImagePage(pdf, scan.imagePath, margin: margin);
      case PdfExportMode.textOnly:
        _addTextPage(pdf, scan.extractedText, margin: margin);
      case PdfExportMode.both:
        await _addCombinedPage(pdf, scan.imagePath, scan.extractedText, margin: margin);
      case PdfExportMode.searchable:
        await _addSearchablePage(pdf, scan);
    }
  }

  /// Creates a searchable PDF page with the image as background
  /// and an invisible text layer overlaid for search/copy.
  Future<void> _addSearchablePage(pw.Document pdf, ScanResult scan) async {
    final imageBytes = await _readImageBytes(scan.imagePath);
    if (imageBytes == null) {
      _addTextPage(pdf, scan.extractedText);
      return;
    }

    final image = pw.MemoryImage(imageBytes);

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (context) {
        final pageWidth = context.page.pageFormat.availableWidth;
        final pageHeight = context.page.pageFormat.availableHeight;

        // Build the searchable text layer with positioned invisible text
        final textWidgets = <pw.Widget>[];

        if (scan.textBlocks.isNotEmpty) {
          for (final block in scan.textBlocks) {
            // Text blocks have coordinates relative to image dimensions
            // Position them proportionally on the page
            textWidgets.add(
              pw.Positioned(
                left: block.left * pageWidth,
                top: block.top * pageHeight,
                child: pw.SizedBox(
                  width: block.width * pageWidth,
                  height: block.height * pageHeight,
                  child: pw.Text(
                    block.text,
                    style: pw.TextStyle(
                      fontSize: _estimateFontSize(
                        block.height * pageHeight,
                        block.text,
                      ),
                      color: PdfColor(0, 0, 0, 0), // Invisible text
                    ),
                  ),
                ),
              ),
            );
          }
        }

        return pw.Stack(
          children: [
            // Image layer (visual)
            pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
            // Invisible text layer (searchable)
            if (textWidgets.isNotEmpty)
              pw.Positioned.fill(
                child: pw.Stack(children: textWidgets),
              ),
          ],
        );
      },
    ));

    // If there are no positioned text blocks but we have extracted text,
    // add it as a hidden text at the bottom for searchability
    if (scan.textBlocks.isEmpty && scan.extractedText.isNotEmpty) {
      // Re-add the page with text appended at the end (invisible)
      // Actually, we already added the page above, so add a metadata page
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'OCR Text',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Paragraph(
              text: scan.extractedText,
              style: const pw.TextStyle(fontSize: 11),
            ),
          ],
        ),
      ));
    }
  }

  double _estimateFontSize(double blockHeight, String text) {
    final lineCount = text.split('\n').length;
    final sizePerLine = blockHeight / lineCount;
    // Approximate: font size is roughly 70% of line height
    return (sizePerLine * 0.7).clamp(4.0, 24.0);
  }

  Future<void> _addImagePage(pw.Document pdf, String imagePath, {double margin = 24}) async {
    final imageBytes = await _readImageBytes(imagePath);
    if (imageBytes == null) return;

    final image = pw.MemoryImage(imageBytes);

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(margin),
      build: (context) => pw.Center(
        child: pw.Image(image, fit: pw.BoxFit.contain),
      ),
    ));
  }

  void _addTextPage(pw.Document pdf, String text, {double margin = 24}) {
    if (text.isEmpty) return;

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(margin),
      build: (context) => [
        pw.Paragraph(
          text: text,
          style: const pw.TextStyle(fontSize: 12),
        ),
      ],
    ));
  }

  Future<void> _addCombinedPage(pw.Document pdf, String imagePath, String text, {double margin = 24}) async {
    final imageBytes = await _readImageBytes(imagePath);
    pw.ImageProvider? image;
    if (imageBytes != null) {
      image = pw.MemoryImage(imageBytes);
    }

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.all(margin),
      build: (context) => [
        if (image != null)
          pw.Container(
            constraints: const pw.BoxConstraints(maxHeight: 350),
            child: pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        if (image != null) pw.SizedBox(height: 16),
        if (text.isNotEmpty)
          pw.Paragraph(
            text: text,
            style: const pw.TextStyle(fontSize: 11),
          ),
      ],
    ));
  }
}
