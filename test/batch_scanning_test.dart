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

  tearDown(() async {
    await db.close();
  });

  ScanResult makeScan(String imagePath, {String text = ''}) {
    return ScanResult(
      id: '',
      imagePath: imagePath,
      extractedText: text,
      textBlocks: const [],
      createdAt: DateTime.now(),
    );
  }

  group('ScanRepository pageOrder', () {
    test('saveScan stores pageOrder', () async {
      // Create a project first
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Test Project',
            createdAt: DateTime.now(),
          ));

      await scanRepo.saveScan(
        makeScan('/img/page1.jpg'),
        projectId: projectId,
        pageOrder: 0,
      );
      await scanRepo.saveScan(
        makeScan('/img/page2.jpg'),
        projectId: projectId,
        pageOrder: 1,
      );
      await scanRepo.saveScan(
        makeScan('/img/page3.jpg'),
        projectId: projectId,
        pageOrder: 2,
      );

      final scans = await scanRepo.getScansByProject(projectId);
      expect(scans.length, 3);
      expect(scans[0].imagePath, '/img/page1.jpg');
      expect(scans[1].imagePath, '/img/page2.jpg');
      expect(scans[2].imagePath, '/img/page3.jpg');
    });

    test('getScansByProject orders by pageOrder', () async {
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Order Test',
            createdAt: DateTime.now(),
          ));

      // Insert in reverse pageOrder
      await scanRepo.saveScan(
        makeScan('/img/c.jpg'),
        projectId: projectId,
        pageOrder: 2,
      );
      await scanRepo.saveScan(
        makeScan('/img/a.jpg'),
        projectId: projectId,
        pageOrder: 0,
      );
      await scanRepo.saveScan(
        makeScan('/img/b.jpg'),
        projectId: projectId,
        pageOrder: 1,
      );

      final scans = await scanRepo.getScansByProject(projectId);
      expect(scans[0].imagePath, '/img/a.jpg');
      expect(scans[1].imagePath, '/img/b.jpg');
      expect(scans[2].imagePath, '/img/c.jpg');
    });

    test('reorderScans updates page order', () async {
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Reorder Test',
            createdAt: DateTime.now(),
          ));

      final id1 = await scanRepo.saveScan(
        makeScan('/img/1.jpg'),
        projectId: projectId,
        pageOrder: 0,
      );
      final id2 = await scanRepo.saveScan(
        makeScan('/img/2.jpg'),
        projectId: projectId,
        pageOrder: 1,
      );
      final id3 = await scanRepo.saveScan(
        makeScan('/img/3.jpg'),
        projectId: projectId,
        pageOrder: 2,
      );

      // Reverse the order: 3, 1, 2
      await scanRepo.reorderScans(projectId, [id3, id1, id2]);

      final scans = await scanRepo.getScansByProject(projectId);
      expect(scans[0].imagePath, '/img/3.jpg');
      expect(scans[1].imagePath, '/img/1.jpg');
      expect(scans[2].imagePath, '/img/2.jpg');
    });

    test('getNextPageOrder returns correct next order', () async {
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Next Order Test',
            createdAt: DateTime.now(),
          ));

      // Empty project
      expect(await scanRepo.getNextPageOrder(projectId), 0);

      await scanRepo.saveScan(
        makeScan('/img/1.jpg'),
        projectId: projectId,
        pageOrder: 0,
      );
      expect(await scanRepo.getNextPageOrder(projectId), 1);

      await scanRepo.saveScan(
        makeScan('/img/2.jpg'),
        projectId: projectId,
        pageOrder: 1,
      );
      expect(await scanRepo.getNextPageOrder(projectId), 2);
    });

    test('deleteScan removes scan from project', () async {
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Delete Test',
            createdAt: DateTime.now(),
          ));

      final id1 = await scanRepo.saveScan(
        makeScan('/img/1.jpg'),
        projectId: projectId,
        pageOrder: 0,
      );
      await scanRepo.saveScan(
        makeScan('/img/2.jpg'),
        projectId: projectId,
        pageOrder: 1,
      );

      await scanRepo.deleteScan(id1);

      final scans = await scanRepo.getScansByProject(projectId);
      expect(scans.length, 1);
      expect(scans[0].imagePath, '/img/2.jpg');
    });

    test('adding pages to existing project with correct pageOrder', () async {
      final projectId = await db
          .into(db.projects)
          .insert(ProjectsCompanion.insert(
            name: 'Add Pages Test',
            createdAt: DateTime.now(),
          ));

      // Initial scan
      await scanRepo.saveScan(
        makeScan('/img/original.jpg', text: 'original'),
        projectId: projectId,
        pageOrder: 0,
      );

      // Add more pages
      var nextOrder = await scanRepo.getNextPageOrder(projectId);
      expect(nextOrder, 1);

      await scanRepo.saveScan(
        makeScan('/img/added1.jpg', text: 'added1'),
        projectId: projectId,
        pageOrder: nextOrder++,
      );
      await scanRepo.saveScan(
        makeScan('/img/added2.jpg', text: 'added2'),
        projectId: projectId,
        pageOrder: nextOrder++,
      );

      final scans = await scanRepo.getScansByProject(projectId);
      expect(scans.length, 3);
      expect(scans[0].imagePath, '/img/original.jpg');
      expect(scans[1].imagePath, '/img/added1.jpg');
      expect(scans[2].imagePath, '/img/added2.jpg');
    });
  });
}
