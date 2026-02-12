import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late ScanRepository scanRepo;

  setUp(() {
    db = AppDatabase.forTesting();
    scanRepo = ScanRepository(db);
  });

  tearDown(() => db.close());

  Future<int> createScan({String text = 'test'}) async {
    return scanRepo.saveScan(ScanResult(
      id: '0',
      imagePath: '/test/image.jpg',
      extractedText: text,
      textBlocks: [],
      createdAt: DateTime.now(),
    ));
  }

  group('ScanRepository tags', () {
    test('addTag adds a tag to scan', () async {
      final scanId = await createScan();
      await scanRepo.addTag(scanId, 'important');

      final tags = await scanRepo.getAllTags();
      expect(tags, contains('important'));
    });

    test('addTag does not duplicate existing tag', () async {
      final scanId = await createScan();
      await scanRepo.addTag(scanId, 'urgent');
      await scanRepo.addTag(scanId, 'urgent');

      final tags = await scanRepo.getAllTags();
      expect(tags.where((t) => t == 'urgent').length, 1);
    });

    test('removeTag removes a tag from scan', () async {
      final scanId = await createScan();
      await scanRepo.addTag(scanId, 'temp');
      await scanRepo.removeTag(scanId, 'temp');

      final tags = await scanRepo.getAllTags();
      expect(tags, isNot(contains('temp')));
    });

    test('getAllTags returns tags from multiple scans', () async {
      final id1 = await createScan(text: 'first');
      final id2 = await createScan(text: 'second');

      await scanRepo.addTag(id1, 'work');
      await scanRepo.addTag(id1, 'invoice');
      await scanRepo.addTag(id2, 'personal');
      await scanRepo.addTag(id2, 'work');

      final tags = await scanRepo.getAllTags();
      expect(tags, containsAll(['work', 'invoice', 'personal']));
    });

    test('getScansByTag returns matching scans', () async {
      final id1 = await createScan(text: 'tagged scan');
      await createScan(text: 'untagged scan');

      await scanRepo.addTag(id1, 'review');

      final results = await scanRepo.getScansByTag('review');
      expect(results.length, 1);
      expect(results.first.extractedText, 'tagged scan');
    });

    test('getScansByTag does not partial match', () async {
      final id1 = await createScan(text: 'scan1');
      await scanRepo.addTag(id1, 'work');

      // Should not match "working" when searching for "work"
      final results = await scanRepo.getScansByTag('working');
      expect(results, isEmpty);
    });
  });
}
