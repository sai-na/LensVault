import 'dart:io';

import 'package:lens_vault/domain/entities/project.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum PdfExportMode { imagesOnly, textOnly, both }

class ExportService {
  Future<String> exportAsPdf(Project project, PdfExportMode mode) async {
    final pdf = pw.Document();

    for (final scan in project.scans) {
      switch (mode) {
        case PdfExportMode.imagesOnly:
          _addImagePage(pdf, scan.imagePath);
        case PdfExportMode.textOnly:
          _addTextPage(pdf, scan.extractedText);
        case PdfExportMode.both:
          _addCombinedPage(pdf, scan.imagePath, scan.extractedText);
      }
    }

    // If no scans, add empty page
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

  void _addImagePage(pw.Document pdf, String imagePath) {
    final file = File(imagePath);
    if (!file.existsSync()) return;

    final imageBytes = file.readAsBytesSync();
    final image = pw.MemoryImage(imageBytes);

    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (context) => pw.Center(
        child: pw.Image(image, fit: pw.BoxFit.contain),
      ),
    ));
  }

  void _addTextPage(pw.Document pdf, String text) {
    if (text.isEmpty) return;

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (context) => [
        pw.Paragraph(
          text: text,
          style: const pw.TextStyle(fontSize: 12),
        ),
      ],
    ));
  }

  void _addCombinedPage(pw.Document pdf, String imagePath, String text) {
    final file = File(imagePath);
    pw.ImageProvider? image;
    if (file.existsSync()) {
      image = pw.MemoryImage(file.readAsBytesSync());
    }

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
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
