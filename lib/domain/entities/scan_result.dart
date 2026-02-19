enum ScanType { document, receipt, card, other }

class OcrTextBlock {
  final String text;
  final double left;
  final double top;
  final double width;
  final double height;

  const OcrTextBlock({
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });
}

class ScanResult {
  final String id;
  final String imagePath;
  final String extractedText;
  final List<OcrTextBlock> textBlocks;
  final DateTime createdAt;
  final ScanType scanType;
  final int? projectId;

  const ScanResult({
    required this.id,
    required this.imagePath,
    required this.extractedText,
    required this.textBlocks,
    required this.createdAt,
    this.scanType = ScanType.document,
    this.projectId,
  });

  bool get hasText => extractedText.isNotEmpty;

  int get wordCount =>
      extractedText.isEmpty ? 0 : extractedText.split(RegExp(r'\s+')).length;
}
