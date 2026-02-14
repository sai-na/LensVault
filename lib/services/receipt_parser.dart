import 'package:lens_vault/domain/entities/receipt.dart';

class ReceiptParser {
  // Price pattern: supports $, ₹, €, £, ¥, kr, Rs and comma-separated amounts
  static final _pricePattern = RegExp(
    r'(?:[\$₹€£¥]|kr\.?\s?|Rs\.?\s?)\s*(\d{1,3}(?:,\d{2,3})*\.\d{2})\b'
    r'|'
    r'\b(\d{1,3}(?:,\d{2,3})*\.\d{2})\b',
  );

  // Currency symbol detection
  static final _currencySymbols = RegExp(r'[\$₹€£¥]|(?:^|\s)(kr\.?|Rs\.?)\s');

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

  /// Extracts the numeric value from a price pattern match.
  static double? _parsePrice(RegExpMatch match) {
    final raw = match.group(1) ?? match.group(2);
    if (raw == null) return null;
    return double.tryParse(raw.replaceAll(',', ''));
  }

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
    final lines = text.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final trimmed = lines[i].trim();
      if (trimmed.isEmpty) continue;
      if (_pricePattern.hasMatch(trimmed) &&
          trimmed.length > 5 &&
          !_totalPattern.hasMatch(trimmed) &&
          !_taxPattern.hasMatch(trimmed) &&
          !_subtotalPattern.hasMatch(trimmed)) {
        count++;
      } else if (trimmed.length >= 3 &&
          !_pricePattern.hasMatch(trimmed) &&
          i + 1 < lines.length) {
        // Check if next line is just a price (multi-line item)
        final nextTrimmed = lines[i + 1].trim();
        final nextPrice = _pricePattern.firstMatch(nextTrimmed);
        if (nextPrice != null) {
          final textBeforePrice =
              nextTrimmed.substring(0, nextPrice.start).trim();
          if (textBeforePrice.length < 3) {
            count++;
            i++; // Skip the price line
          }
        }
      }
    }
    return count;
  }

  /// Detects the currency symbol used in the receipt text.
  static String detectCurrency(List<String> lines) {
    final counts = <String, int>{};
    for (final line in lines) {
      for (final match in _currencySymbols.allMatches(line)) {
        var symbol = match.group(0)!.trim();
        // Normalize kr/Rs variants
        if (symbol.startsWith('kr')) {
          symbol = 'kr';
        } else if (symbol.startsWith('Rs')) {
          symbol = '₹'; // Indian Rupee
        }
        counts[symbol] = (counts[symbol] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return '\$';
    // Return the most frequently occurring symbol
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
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
    final currency = detectCurrency(lines);

    return Receipt(
      storeName: storeName,
      date: date,
      items: items,
      subtotal: subtotal,
      tax: tax,
      total: total,
      category: ReceiptCategory.other,
      currency: currency,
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
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (labelPattern.hasMatch(line)) {
        // Try same line first
        final priceMatch = _pricePattern.firstMatch(line);
        if (priceMatch != null) {
          return _parsePrice(priceMatch);
        }
        // Look ahead to next non-empty line for the amount
        for (int j = i + 1; j < lines.length && j <= i + 2; j++) {
          if (lines[j].isEmpty) continue;
          final nextMatch = _pricePattern.firstMatch(lines[j]);
          if (nextMatch != null) {
            return _parsePrice(nextMatch);
          }
          break; // Only check the next non-empty line
        }
      }
    }
    return null;
  }

  /// Extracts quantity from an item name string.
  static ({String name, int quantity}) extractQuantity(String name) {
    int quantity = 1;

    // Pattern 1: "2x Item" or "2 x Item" or "2 X Item" at start
    final prefixQty = RegExp(r'^(\d+)\s*[xX]\s+').firstMatch(name);
    if (prefixQty != null) {
      quantity = int.tryParse(prefixQty.group(1)!) ?? 1;
      name = name.substring(prefixQty.end).trim();
      return (name: name, quantity: quantity);
    }

    // Pattern 2: "2 @ $5.00" or "2@ Item" at start
    final atPrefix = RegExp(r'^(\d+)\s*@\s*').firstMatch(name);
    if (atPrefix != null) {
      quantity = int.tryParse(atPrefix.group(1)!) ?? 1;
      name = name.substring(atPrefix.end).trim();
      return (name: name, quantity: quantity);
    }

    // Pattern 3: "Item x2" or "Item X2" at end
    final suffixQty = RegExp(r'\s+[xX](\d+)\s*$').firstMatch(name);
    if (suffixQty != null) {
      quantity = int.tryParse(suffixQty.group(1)!) ?? 1;
      name = name.substring(0, suffixQty.start).trim();
      return (name: name, quantity: quantity);
    }

    // Pattern 4: "Item (qty: 2)" or "(qty 2)"
    final qtyParen =
        RegExp(r'\s*\(qty[:\s]*(\d+)\)\s*$', caseSensitive: false)
            .firstMatch(name);
    if (qtyParen != null) {
      quantity = int.tryParse(qtyParen.group(1)!) ?? 1;
      name = name.substring(0, qtyParen.start).trim();
      return (name: name, quantity: quantity);
    }

    return (name: name, quantity: quantity);
  }

  List<ReceiptItem> _extractItems(List<String> lines) {
    final items = <ReceiptItem>[];
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];
      if (line.isEmpty || line.length < 3) {
        i++;
        continue;
      }

      // Skip keyword lines
      if (_totalPattern.hasMatch(line) ||
          _taxPattern.hasMatch(line) ||
          _subtotalPattern.hasMatch(line) ||
          _skipPattern.hasMatch(line)) {
        i++;
        continue;
      }

      final priceMatch = _pricePattern.firstMatch(line);

      if (priceMatch != null) {
        // Price on same line as name
        final price = _parsePrice(priceMatch);
        if (price != null && price > 0) {
          var name = line.substring(0, priceMatch.start).trim();
          final qtyResult = extractQuantity(name);
          name = qtyResult.name;
          final quantity = qtyResult.quantity;

          if (name.isNotEmpty && name.length >= 2) {
            items.add(ReceiptItem(
              name: name,
              price: price,
              quantity: quantity,
            ));
          }
        }
        i++;
      } else {
        // No price on this line — look ahead for price on next line
        if (i + 1 < lines.length) {
          final nextLine = lines[i + 1].trim();
          final nextPrice = _pricePattern.firstMatch(nextLine);
          if (nextPrice != null) {
            final price = _parsePrice(nextPrice);
            final textBeforePrice =
                nextLine.substring(0, nextPrice.start).trim();
            // Accept if next line is essentially just a price (no significant text before it)
            if (price != null &&
                price > 0 &&
                textBeforePrice.length < 3 &&
                !_totalPattern.hasMatch(line) &&
                !_taxPattern.hasMatch(line) &&
                !_subtotalPattern.hasMatch(line) &&
                !_skipPattern.hasMatch(line)) {
              var name = line.trim();
              final qtyResult = extractQuantity(name);
              name = qtyResult.name;
              final quantity = qtyResult.quantity;

              if (name.isNotEmpty && name.length >= 2) {
                items.add(ReceiptItem(
                  name: name,
                  price: price,
                  quantity: quantity,
                ));
                i += 2; // Skip both lines
                continue;
              }
            }
          }
        }
        i++;
      }
    }

    return items;
  }
}
