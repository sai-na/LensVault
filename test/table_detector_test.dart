import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/detected_table.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/table_detector.dart';

void main() {
  late TableDetector detector;

  setUp(() {
    detector = TableDetector();
  });

  /// Helper to create OcrTextBlock at given position.
  OcrTextBlock block(String text, double left, double top,
      {double width = 80, double height = 20}) {
    return OcrTextBlock(
      text: text,
      left: left,
      top: top,
      width: width,
      height: height,
    );
  }

  group('TableDetector', () {
    group('looksLikeTable', () {
      test('returns false for empty blocks', () {
        expect(detector.looksLikeTable([]), isFalse);
      });

      test('returns false for single block', () {
        expect(
          detector.looksLikeTable([block('Hello', 0, 0)]),
          isFalse,
        );
      });

      test('returns false for single column of text', () {
        // All blocks in a single column (same X, different Y)
        final blocks = [
          block('Line 1', 10, 0),
          block('Line 2', 10, 30),
          block('Line 3', 10, 60),
        ];
        expect(detector.looksLikeTable(blocks), isFalse);
      });

      test('returns true for 2x2 grid', () {
        final blocks = [
          block('A', 0, 0),
          block('B', 100, 0),
          block('C', 0, 30),
          block('D', 100, 30),
        ];
        expect(detector.looksLikeTable(blocks), isTrue);
      });

      test('returns true for 3x3 grid', () {
        final blocks = [
          block('Name', 0, 0),
          block('Age', 100, 0),
          block('City', 200, 0),
          block('Alice', 0, 30),
          block('30', 100, 30),
          block('NYC', 200, 30),
          block('Bob', 0, 60),
          block('25', 100, 60),
          block('LA', 200, 60),
        ];
        expect(detector.looksLikeTable(blocks), isTrue);
      });
    });

    group('detectTable', () {
      test('returns null for insufficient blocks', () {
        expect(detector.detectTable([block('X', 0, 0)]), isNull);
      });

      test('returns null for single-column data', () {
        final blocks = [
          block('A', 10, 0),
          block('B', 10, 30),
          block('C', 10, 60),
        ];
        expect(detector.detectTable(blocks), isNull);
      });

      test('detects 2x2 table correctly', () {
        final blocks = [
          block('Header1', 0, 0),
          block('Header2', 150, 0),
          block('Val1', 0, 30),
          block('Val2', 150, 30),
        ];

        final table = detector.detectTable(blocks);
        expect(table, isNotNull);
        expect(table!.columnCount, 2);
        expect(table.headers, ['Header1', 'Header2']);
        expect(table.rows.length, 1);
        expect(table.rows[0], ['Val1', 'Val2']);
      });

      test('detects 3x3 table with correct row/column mapping', () {
        final blocks = [
          block('Name', 0, 0),
          block('Age', 150, 0),
          block('City', 300, 0),
          block('Alice', 0, 40),
          block('30', 150, 40),
          block('NYC', 300, 40),
          block('Bob', 0, 80),
          block('25', 150, 80),
          block('LA', 300, 80),
        ];

        final table = detector.detectTable(blocks);
        expect(table, isNotNull);
        expect(table!.columnCount, 3);
        expect(table.rowCount, 2); // 2 data rows (header excluded)
        expect(table.headers, ['Name', 'Age', 'City']);
        expect(table.rows[0], ['Alice', '30', 'NYC']);
        expect(table.rows[1], ['Bob', '25', 'LA']);
      });

      test('handles blocks inserted out of order', () {
        // Blocks not in reading order
        final blocks = [
          block('D', 150, 30),
          block('A', 0, 0),
          block('C', 0, 30),
          block('B', 150, 0),
        ];

        final table = detector.detectTable(blocks);
        expect(table, isNotNull);
        expect(table!.headers, ['A', 'B']);
        expect(table.rows[0], ['C', 'D']);
      });

      test('handles slightly misaligned rows', () {
        // Y coordinates slightly different within same row
        final blocks = [
          block('A', 0, 0),
          block('B', 150, 3), // slight misalignment
          block('C', 0, 30),
          block('D', 150, 28), // slight misalignment
        ];

        final table = detector.detectTable(blocks);
        expect(table, isNotNull);
        expect(table!.columnCount, 2);
        expect(table.headers, ['A', 'B']);
        expect(table.rows[0], ['C', 'D']);
      });
    });

    group('DetectedTable', () {
      test('toGrid includes headers and rows', () {
        const table = DetectedTable(
          headers: ['A', 'B'],
          rows: [
            ['1', '2'],
            ['3', '4'],
          ],
        );

        final grid = table.toGrid();
        expect(grid.length, 3);
        expect(grid[0], ['A', 'B']);
        expect(grid[1], ['1', '2']);
        expect(grid[2], ['3', '4']);
      });

      test('toCsv generates valid CSV', () {
        const table = DetectedTable(
          headers: ['Name', 'Age'],
          rows: [
            ['Alice', '30'],
            ['Bob', '25'],
          ],
        );

        final csv = table.toCsv();
        expect(csv, contains('Name,Age'));
        expect(csv, contains('Alice,30'));
        expect(csv, contains('Bob,25'));
      });

      test('isEmpty returns true for empty table', () {
        const table = DetectedTable(headers: ['', ''], rows: []);
        expect(table.isEmpty, isTrue);
      });

      test('isEmpty returns false for table with data', () {
        const table = DetectedTable(
          headers: ['A', 'B'],
          rows: [
            ['1', '2']
          ],
        );
        expect(table.isEmpty, isFalse);
      });

      test('columnCount and rowCount', () {
        const table = DetectedTable(
          headers: ['X', 'Y', 'Z'],
          rows: [
            ['1', '2', '3'],
            ['4', '5', '6'],
          ],
        );
        expect(table.columnCount, 3);
        expect(table.rowCount, 2);
      });
    });
  });
}
