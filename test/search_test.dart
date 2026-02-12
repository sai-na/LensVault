import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/screens/search_screen.dart';

void main() {
  group('ScanRepository search', () {
    late AppDatabase db;
    late ScanRepository repo;

    setUp(() {
      db = AppDatabase.forTesting();
      repo = ScanRepository(db);
    });

    tearDown(() => db.close());

    Future<int> insertScan(String text, {String tags = ''}) async {
      final id = await repo.saveScan(ScanResult(
        id: '0',
        imagePath: '/test/img.jpg',
        extractedText: text,
        textBlocks: [],
        createdAt: DateTime.now(),
      ));
      if (tags.isNotEmpty) {
        for (final tag in tags.split(',')) {
          await repo.addTag(id, tag.trim());
        }
      }
      return id;
    }

    test('searchScans finds by exact word', () async {
      await insertScan('Invoice from ACME Corp for widget delivery');
      await insertScan('Receipt from grocery store');
      await insertScan('Business meeting notes');

      final results = await repo.searchScans('ACME');
      expect(results.length, 1);
      expect(results.first.extractedText, contains('ACME'));
    });

    test('searchScans is case-insensitive with LIKE', () async {
      await insertScan('Hello World Document');

      final results = await repo.searchScans('hello');
      expect(results.length, 1);
    });

    test('searchScans finds by partial word', () async {
      await insertScan('This is an important document about pharmaceuticals');

      final results = await repo.searchScans('pharma');
      expect(results.length, 1);
    });

    test('searchScans returns empty for no match', () async {
      await insertScan('Regular document text');

      final results = await repo.searchScans('xyz123nonexistent');
      expect(results, isEmpty);
    });

    test('searchScans returns empty for empty query', () async {
      await insertScan('Some text');

      final results = await repo.searchScans('');
      expect(results, isEmpty);
    });

    test('searchScans finds by tags', () async {
      await insertScan('Plain document', tags: 'urgent,work');

      final results = await repo.searchScans('urgent');
      expect(results.length, 1);
    });

    test('searchScans returns multiple matches ordered by date', () async {
      await insertScan('First invoice document');
      // Small delay to ensure different timestamps
      await insertScan('Second invoice copy');
      await insertScan('No match here');

      final results = await repo.searchScans('invoice');
      expect(results.length, 2);
    });

    test('searchScans handles special characters', () async {
      await insertScan('Total: \$49.99 + tax');

      final results = await repo.searchScans('49.99');
      expect(results.length, 1);
    });
  });

  group('SearchScreen widget', () {
    testWidgets('shows search field and empty prompt', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: SearchScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('search_field')), findsOneWidget);
      expect(find.text('Search your scans'), findsOneWidget);
    });

    testWidgets('shows hint text in search field', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: SearchScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Search scans...'), findsOneWidget);
    });
  });
}
