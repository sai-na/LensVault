import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart' hide Project;
import 'package:lens_vault/data/repositories/project_repository.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late ProjectRepository projectRepo;
  late ScanRepository scanRepo;

  setUp(() {
    db = AppDatabase.forTesting();
    scanRepo = ScanRepository(db);
    projectRepo = ProjectRepository(db, scanRepo);
  });

  tearDown(() => db.close());

  group('ProjectRepository', () {
    test('createProject returns id', () async {
      final id = await projectRepo.createProject('My Project');
      expect(id, greaterThan(0));
    });

    test('getAllProjects returns all created projects', () async {
      await projectRepo.createProject('First');
      await projectRepo.createProject('Second');

      final projects = await projectRepo.getAllProjects();
      expect(projects, hasLength(2));
      final names = projects.map((p) => p.name).toSet();
      expect(names, containsAll(['First', 'Second']));
    });

    test('getProjectWithScans returns project with its scans', () async {
      final projectId = await projectRepo.createProject('Test Project');
      await scanRepo.saveScan(
        ScanResult(
          id: '0',
          imagePath: '/tmp/a.jpg',
          extractedText: 'Page 1',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
        projectId: projectId,
      );
      await scanRepo.saveScan(
        ScanResult(
          id: '0',
          imagePath: '/tmp/b.jpg',
          extractedText: 'Page 2',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 2),
        ),
        projectId: projectId,
      );

      final project = await projectRepo.getProjectWithScans(projectId);
      expect(project, isNotNull);
      expect(project!.name, 'Test Project');
      expect(project.scans, hasLength(2));
      expect(project.scanCount, 2);
    });

    test('deleteProject removes project and its scans', () async {
      final projectId = await projectRepo.createProject('Delete Me');
      await scanRepo.saveScan(
        ScanResult(
          id: '0',
          imagePath: '/tmp/x.jpg',
          extractedText: 'text',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
        projectId: projectId,
      );

      await projectRepo.deleteProject(projectId);

      final projects = await projectRepo.getAllProjects();
      expect(projects, isEmpty);

      final scans = await scanRepo.getAllScans();
      expect(scans, isEmpty);
    });

    test('renameProject updates name', () async {
      final id = await projectRepo.createProject('Old Name');
      await projectRepo.renameProject(id, 'New Name');

      final project = await projectRepo.getProjectWithScans(id);
      expect(project!.name, 'New Name');
    });

    test('getAllProjects includes scan count', () async {
      final id = await projectRepo.createProject('With Scans');
      await scanRepo.saveScan(
        ScanResult(
          id: '0',
          imagePath: '/tmp/a.jpg',
          extractedText: 'text',
          textBlocks: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
        projectId: id,
      );

      final projects = await projectRepo.getAllProjects();
      expect(projects.first.scanCount, 1);
    });
  });
}
