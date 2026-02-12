import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/services/business_card_parser.dart';

void main() {
  late BusinessCardParser parser;

  setUp(() {
    parser = BusinessCardParser();
  });

  group('BusinessCardParser', () {
    test('parses card with name, title, email, phone', () {
      const text = '''
John Smith
Senior Software Engineer
Acme Corporation
john.smith@acme.com
+1 (555) 123-4567
www.acme.com
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.name, 'John Smith');
      expect(contact.email, 'john.smith@acme.com');
      expect(contact.phone, contains('555'));
      expect(contact.website, contains('acme.com'));
      expect(contact.jobTitle, contains('Engineer'));
    });

    test('parses card with company derived from email', () {
      const text = '''
Jane Doe
jane@techstartup.io
555-987-6543
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.name, 'Jane Doe');
      expect(contact.email, 'jane@techstartup.io');
      expect(contact.phone, isNotNull);
    });

    test('extracts email correctly', () {
      const text = '''
Bob Wilson
Director of Marketing
bob.wilson@company.org
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.email, 'bob.wilson@company.org');
      expect(contact.jobTitle, contains('Director'));
    });

    test('extracts phone with country code', () {
      const text = '''
Alice Chen
CEO
+86 138-0013-8000
alice@example.com
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.phone, contains('138'));
      expect(contact.name, 'Alice Chen');
      expect(contact.jobTitle, contains('CEO'));
    });

    test('handles card with address', () {
      const text = '''
Mike Johnson
Consultant
mike@consulting.com
123 Main Street
New York, NY 10001
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.name, 'Mike Johnson');
      expect(contact.address, isNotNull);
      expect(contact.address, contains('Street'));
    });

    test('handles minimal card with just name and email', () {
      const text = '''
Sarah Parker
sarah@gmail.com
''';
      final contact = parser.parseBusinessCard(text);

      expect(contact.name, 'Sarah Parker');
      expect(contact.email, 'sarah@gmail.com');
    });

    test('returns Unknown for empty text', () {
      final contact = parser.parseBusinessCard('');
      expect(contact.name, 'Unknown');
    });

    test('toFormattedText produces readable output', () {
      const text = '''
John Smith
VP of Engineering
TechCorp
john@techcorp.com
555-123-4567
''';
      final contact = parser.parseBusinessCard(text);
      final formatted = contact.toFormattedText();

      expect(formatted, contains('John Smith'));
      expect(formatted, contains('john@techcorp.com'));
    });
  });

  group('looksLikeBusinessCard', () {
    test('returns true for card-like text with email and title', () {
      const text = '''
John Smith
Senior Developer
john@company.com
555-123-4567
''';
      expect(BusinessCardParser.looksLikeBusinessCard(text), isTrue);
    });

    test('returns false for long document text', () {
      final text = 'Lorem ipsum dolor sit amet. ' * 50;
      expect(BusinessCardParser.looksLikeBusinessCard(text), isFalse);
    });

    test('returns false for empty text', () {
      expect(BusinessCardParser.looksLikeBusinessCard(''), isFalse);
    });

    test('returns false for receipt-like text', () {
      const text = '''
WALMART
Milk \$3.49
Bread \$2.99
Total \$6.48
''';
      expect(BusinessCardParser.looksLikeBusinessCard(text), isFalse);
    });
  });
}
