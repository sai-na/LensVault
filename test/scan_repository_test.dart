import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late ScanRepository repo;

  setUp(() {
    db = AppDatabase.forTesting();
    repo = ScanRepository(db);
  });

  tearDown(() => db.close());

  group('ScanRepository', () {
    test('saveScan inserts and returns id', () async {
      final result = ScanResult(
        id: '0',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Hello World',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      final id = await repo.saveScan(result);
      expect(id, greaterThan(0));
    });

    test('getAllScans returns saved scans ordered by date desc', () async {
      final older = ScanResult(
        id: '0',
        imagePath: '/tmp/old.jpg',
        extractedText: 'Old text',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );
      final newer = ScanResult(
        id: '0',
        imagePath: '/tmp/new.jpg',
        extractedText: 'New text',
        textBlocks: const [],
        createdAt: DateTime(2026, 6, 1),
      );

      await repo.saveScan(older);
      await repo.saveScan(newer);

      final scans = await repo.getAllScans();
      expect(scans, hasLength(2));
      expect(scans.first.extractedText, 'New text');
      expect(scans.last.extractedText, 'Old text');
    });

    test('getScanById returns correct scan', () async {
      final result = ScanResult(
        id: '0',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Find me',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      final id = await repo.saveScan(result);
      final found = await repo.getScanById(id);

      expect(found, isNotNull);
      expect(found!.extractedText, 'Find me');
      expect(found.imagePath, '/tmp/test.jpg');
    });

    test('getScanById returns null for nonexistent id', () async {
      final found = await repo.getScanById(999);
      expect(found, isNull);
    });

    test('deleteScan removes the scan', () async {
      final result = ScanResult(
        id: '0',
        imagePath: '/tmp/test.jpg',
        extractedText: 'Delete me',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      );

      final id = await repo.saveScan(result);
      await repo.deleteScan(id);

      final scans = await repo.getAllScans();
      expect(scans, isEmpty);
    });

    test('searchScans finds matching text', () async {
      await repo.saveScan(ScanResult(
        id: '0',
        imagePath: '/tmp/a.jpg',
        extractedText: 'Flutter is great',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
      ));
      await repo.saveScan(ScanResult(
        id: '0',
        imagePath: '/tmp/b.jpg',
        extractedText: 'Dart is fast',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 2),
      ));

      final results = await repo.searchScans('Flutter');
      expect(results, hasLength(1));
      expect(results.first.extractedText, 'Flutter is great');
    });

    test('saves and retrieves scanType correctly', () async {
      final result = ScanResult(
        id: '0',
        imagePath: '/tmp/receipt.jpg',
        extractedText: 'Total: \$50',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
        scanType: ScanType.receipt,
      );

      final id = await repo.saveScan(result);
      final found = await repo.getScanById(id);
      expect(found!.scanType, ScanType.receipt);
    });
  });
}
