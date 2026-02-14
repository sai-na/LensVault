import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/receipt_parser.dart';

void main() {
  late ReceiptParser parser;

  setUp(() {
    parser = ReceiptParser();
  });

  group('ReceiptParser', () {
    test('parses grocery receipt with items and total', () {
      const text = '''
WALMART SUPERCENTER
Store #1234
01/15/2026

MILK 2% GAL           \$3.49
BREAD WHITE           \$2.99
EGGS LARGE 12CT       \$4.29
BANANAS               \$1.19

SUBTOTAL              \$11.96
TAX                   \$0.72
TOTAL                 \$12.68

VISA ****1234
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.storeName, contains('WALMART'));
      expect(receipt.date, isNotNull);
      expect(receipt.date!.month, 1);
      expect(receipt.date!.day, 15);
      expect(receipt.date!.year, 2026);
      expect(receipt.items, hasLength(4));
      expect(receipt.items[0].name, contains('MILK'));
      expect(receipt.items[0].price, 3.49);
      expect(receipt.subtotal, 11.96);
      expect(receipt.tax, 0.72);
      expect(receipt.total, 12.68);
    });

    test('parses restaurant receipt', () {
      const text = '''
THE GOOD DINER
123 Main St

Burger Deluxe         \$14.99
Fries                 \$4.50
Soda                  \$2.50

Subtotal              \$22.99
Sales Tax             \$1.84
Total                 \$24.83
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.storeName, contains('GOOD DINER'));
      expect(receipt.items, hasLength(3));
      expect(receipt.items[0].price, 14.99);
      expect(receipt.total, 24.83);
    });

    test('parses receipt with quantity prefix', () {
      const text = '''
COSTCO WHOLESALE
02/20/2026

2x Water Case         \$8.99
3x Paper Towels       \$12.49

Total                 \$21.48
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.items, hasLength(2));
      expect(receipt.items[0].quantity, 2);
      expect(receipt.items[0].name, contains('Water'));
      expect(receipt.items[1].quantity, 3);
    });

    test('handles receipt with no items detected', () {
      const text = '''
STORE NAME
Total \$5.00
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.storeName, contains('STORE'));
      expect(receipt.total, 5.00);
      expect(receipt.items, isEmpty);
    });

    test('handles empty text', () {
      final receipt = parser.parseReceipt('');

      expect(receipt.storeName, 'Unknown Store');
      expect(receipt.items, isEmpty);
      expect(receipt.total, isNull);
    });

    test('extracts date in different formats', () {
      const text = '''
STORE
12-25-2025
Item \$1.00
Total \$1.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.date, isNotNull);
      expect(receipt.date!.month, 12);
      expect(receipt.date!.day, 25);
    });

    test('extracts 2-digit year dates', () {
      const text = '''
STORE
03/15/26
Item \$1.00
Total \$1.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.date, isNotNull);
      expect(receipt.date!.year, 2026);
    });

    test('parses multi-line items (name on one line, price on next)', () {
      const text = '''
GROCERY STORE
01/10/2026

Organic Milk
\$4.99
Whole Wheat Bread
\$3.49
Fresh Eggs
\$5.29

Total
\$13.77
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.storeName, contains('GROCERY'));
      expect(receipt.items, hasLength(3));
      expect(receipt.items[0].name, contains('Organic Milk'));
      expect(receipt.items[0].price, 4.99);
      expect(receipt.items[1].name, contains('Wheat Bread'));
      expect(receipt.items[2].name, contains('Fresh Eggs'));
      expect(receipt.total, 13.77);
    });

    test('parses multi-line total (keyword on one line, amount on next)', () {
      const text = '''
STORE
Item One \$5.00
Item Two \$3.00
Subtotal
\$8.00
Tax
\$0.64
Total
\$8.64
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.subtotal, 8.00);
      expect(receipt.tax, 0.64);
      expect(receipt.total, 8.64);
    });

    test('parses prices with commas', () {
      const text = '''
ELECTRONICS STORE
01/05/2026

Laptop           \$1,299.99
Monitor          \$549.00

Total            \$1,848.99
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.items, hasLength(2));
      expect(receipt.items[0].price, 1299.99);
      expect(receipt.items[1].price, 549.00);
      expect(receipt.total, 1848.99);
    });

    test('parses suffix quantity (Item x2)', () {
      const text = '''
STORE
01/01/2026

Towel x2         \$9.99
Soap x3          \$4.50

Total            \$14.49
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.items, hasLength(2));
      expect(receipt.items[0].name, 'Towel');
      expect(receipt.items[0].quantity, 2);
      expect(receipt.items[1].name, 'Soap');
      expect(receipt.items[1].quantity, 3);
    });

    test('parses parenthetical quantity (qty: N)', () {
      const text = '''
STORE
Napkins (qty: 4)  \$2.00
Cups (qty: 2)     \$3.00
Total             \$5.00
''';
      final receipt = parser.parseReceipt(text);

      expect(receipt.items, hasLength(2));
      expect(receipt.items[0].name, 'Napkins');
      expect(receipt.items[0].quantity, 4);
      expect(receipt.items[1].name, 'Cups');
      expect(receipt.items[1].quantity, 2);
    });

    test('detects USD currency from dollar signs', () {
      const text = '''
STORE
Item \$5.00
Total \$5.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.currency, '\$');
    });

    test('detects Euro currency', () {
      const text = '''
STORE
Item €5.00
Total €5.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.currency, '€');
    });

    test('detects INR currency from rupee symbol', () {
      const text = '''
STORE
Item ₹500.00
Total ₹500.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.currency, '₹');
    });

    test('detects GBP currency from pound symbol', () {
      const text = '''
STORE
Item £10.00
Total £10.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.currency, '£');
    });

    test('defaults to dollar when no currency symbol found', () {
      const text = '''
STORE
Item 5.00
Total 5.00
''';
      final receipt = parser.parseReceipt(text);
      expect(receipt.currency, '\$');
    });
  });

  group('looksLikeReceipt', () {
    test('returns true for text with total and prices', () {
      const text = '''
Item 1    \$5.99
Item 2    \$3.49
Total     \$9.48
''';
      expect(ReceiptParser.looksLikeReceipt(text), isTrue);
    });

    test('returns false for plain document text', () {
      const text = 'This is a regular document with some text content.';
      expect(ReceiptParser.looksLikeReceipt(text), isFalse);
    });

    test('returns false for empty text', () {
      expect(ReceiptParser.looksLikeReceipt(''), isFalse);
    });

    test('returns true for multiple item-price pairs', () {
      const text = '''
Coffee \$4.50
Muffin \$3.25
Water \$1.99
''';
      expect(ReceiptParser.looksLikeReceipt(text), isTrue);
    });
  });
}
