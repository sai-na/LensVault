import 'package:lens_vault/domain/entities/receipt.dart';

class ReceiptParser {
  // Price pattern: optional $ sign, digits, dot, 2 digits
  static final _pricePattern = RegExp(r'\$?\s*(\d+\.\d{2})\b');

  // Date patterns
  static final _datePatterns = [
    // MM/DD/YYYY or MM-DD-YYYY
    RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})'),
    // MM/DD/YY or MM-DD-YY
    RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2})\b'),
  ];

  // Total keywords
  static final _totalPattern = RegExp(
    r'\b(total|amount\s*due|balance\s*due|grand\s*total)\b',
    caseSensitive: false,
  );

  // Tax keywords
  static final _taxPattern = RegExp(
    r'\b(tax|gst|hst|vat|sales\s*tax)\b',
    caseSensitive: false,
  );

  // Subtotal keywords
  static final _subtotalPattern = RegExp(
    r'\b(subtotal|sub\s*total|sub-total)\b',
    caseSensitive: false,
  );

  // Lines to skip (not items)
  static final _skipPattern = RegExp(
    r'\b(thank|visa|mastercard|debit|credit|change|cash|card|approved|'
    r'transaction|terminal|merchant|auth|ref|receipt|welcome|phone|'
    r'tel|fax|www\.|http|\.com|\.net)\b',
    caseSensitive: false,
  );

  /// Returns true if the text looks like a receipt.
  static bool looksLikeReceipt(String text) {
    if (text.isEmpty) return false;
    final lower = text.toLowerCase();

    final hasTotal = _totalPattern.hasMatch(lower);
    final hasPrices = _pricePattern.allMatches(text).length >= 2;
    final hasItemPricePairs = _countItemPriceLines(text) >= 2;

    return (hasTotal && hasPrices) || hasItemPricePairs;
  }

  static int _countItemPriceLines(String text) {
    int count = 0;
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (_pricePattern.hasMatch(trimmed) &&
          trimmed.length > 5 &&
          !_totalPattern.hasMatch(trimmed) &&
          !_taxPattern.hasMatch(trimmed) &&
          !_subtotalPattern.hasMatch(trimmed)) {
        count++;
      }
    }
    return count;
  }

  /// Parses OCR text into a structured Receipt.
  Receipt parseReceipt(String ocrText) {
    final lines = ocrText.split('\n').map((l) => l.trim()).toList();

    final storeName = _extractStoreName(lines);
    final date = _extractDate(ocrText);
    final total = _extractLabeledAmount(lines, _totalPattern);
    final tax = _extractLabeledAmount(lines, _taxPattern);
    final subtotal = _extractLabeledAmount(lines, _subtotalPattern);
    final items = _extractItems(lines);

    return Receipt(
      storeName: storeName,
      date: date,
      items: items,
      subtotal: subtotal,
      tax: tax,
      total: total,
      category: ReceiptCategory.other,
    );
  }

  String _extractStoreName(List<String> lines) {
    // Store name is typically the first non-empty line(s) before prices appear
    final nameLines = <String>[];
    for (final line in lines) {
      if (line.isEmpty) continue;
      if (_pricePattern.hasMatch(line)) break;
      if (_datePatterns.any((p) => p.hasMatch(line)) && nameLines.isNotEmpty) {
        break;
      }
      if (line.length < 3) continue;
      nameLines.add(line);
      if (nameLines.length >= 2) break;
    }
    return nameLines.isEmpty ? 'Unknown Store' : nameLines.join(' ');
  }

  DateTime? _extractDate(String text) {
    for (final pattern in _datePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          final g1 = int.parse(match.group(1)!);
          final g2 = int.parse(match.group(2)!);
          var g3 = int.parse(match.group(3)!);

          // Handle 2-digit year
          if (g3 < 100) g3 += 2000;

          // Try MM/DD/YYYY
          if (g1 >= 1 && g1 <= 12 && g2 >= 1 && g2 <= 31) {
            return DateTime(g3, g1, g2);
          }
          // Try DD/MM/YYYY
          if (g2 >= 1 && g2 <= 12 && g1 >= 1 && g1 <= 31) {
            return DateTime(g3, g2, g1);
          }
        } catch (_) {
          continue;
        }
      }
    }
    return null;
  }

  double? _extractLabeledAmount(List<String> lines, RegExp labelPattern) {
    for (final line in lines) {
      if (labelPattern.hasMatch(line)) {
        final priceMatch = _pricePattern.firstMatch(line);
        if (priceMatch != null) {
          return double.tryParse(priceMatch.group(1)!);
        }
        // Check the next line sometimes has the amount
      }
    }
    return null;
  }

  List<ReceiptItem> _extractItems(List<String> lines) {
    final items = <ReceiptItem>[];

    for (final line in lines) {
      if (line.isEmpty || line.length < 4) continue;

      // Skip total/tax/subtotal lines
      if (_totalPattern.hasMatch(line)) continue;
      if (_taxPattern.hasMatch(line)) continue;
      if (_subtotalPattern.hasMatch(line)) continue;
      if (_skipPattern.hasMatch(line)) continue;

      final priceMatch = _pricePattern.firstMatch(line);
      if (priceMatch == null) continue;

      final price = double.tryParse(priceMatch.group(1)!);
      if (price == null || price <= 0) continue;

      // Item name is the text before the price
      var name = line.substring(0, priceMatch.start).trim();

      // Clean up common prefixes (quantity like "2x" or "2 x")
      int quantity = 1;
      final qtyMatch = RegExp(r'^(\d+)\s*[xX@]\s*').firstMatch(name);
      if (qtyMatch != null) {
        quantity = int.tryParse(qtyMatch.group(1)!) ?? 1;
        name = name.substring(qtyMatch.end).trim();
      }

      if (name.isEmpty || name.length < 2) continue;

      items.add(ReceiptItem(
        name: name,
        price: price,
        quantity: quantity,
      ));
    }

    return items;
  }
}
