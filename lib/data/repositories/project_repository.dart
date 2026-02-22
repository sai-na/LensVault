import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart' hide Project;
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

class ProjectRepository {
  final AppDatabase _db;
  final ScanRepository _scanRepo;

  ProjectRepository(this._db, this._scanRepo);

  Future<int> createProject(String name) {
    return _db.into(_db.projects).insert(
          ProjectsCompanion.insert(
            name: name,
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<List<Project>> getAllProjects() async {
    // Only show projects not assigned to any folder
    final rows = await (_db.select(_db.projects)
          ..where((t) => t.folderId.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();

    final result = <Project>[];
    for (final row in rows) {
      final scanCount = await _countScans(row.id);
      final firstScan = await _getFirstScan(row.id);
      result.add(Project(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        folderId: row.folderId,
        scanCount: scanCount,
        scans: firstScan != null ? [firstScan] : const [],
      ));
    }
    return result;
  }

  Stream<List<Project>> watchAllProjects() {
    // Only watch projects not assigned to any folder
    final projectStream = (_db.select(_db.projects)
          ..where((t) => t.folderId.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();

    return projectStream.asyncMap((rows) async {
      final result = <Project>[];
      for (final row in rows) {
        final scanCount = await _countScans(row.id);
        final firstScan = await _getFirstScan(row.id);
        result.add(Project(
          id: row.id,
          name: row.name,
          createdAt: row.createdAt,
          folderId: row.folderId,
          scanCount: scanCount,
          scans: firstScan != null ? [firstScan] : const [],
        ));
      }
      return result;
    });
  }

  Future<Project?> getProjectWithScans(int id) async {
    final row = await (_db.select(_db.projects)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;

    final scans = await _scanRepo.getScansByProject(id);
    return Project(
      id: row.id,
      name: row.name,
      createdAt: row.createdAt,
      folderId: row.folderId,
      scans: scans,
      scanCount: scans.length,
    );
  }

  Future<void> deleteProject(int id) async {
    await _scanRepo.deleteByProject(id);
    await (_db.delete(_db.projects)..where((t) => t.id.equals(id))).go();
  }

  Future<void> renameProject(int id, String name) async {
    await (_db.update(_db.projects)..where((t) => t.id.equals(id)))
        .write(ProjectsCompanion(name: Value(name)));
  }

  Future<void> moveProjectToFolder(int projectId, int? folderId) async {
    await (_db.update(_db.projects)..where((t) => t.id.equals(projectId)))
        .write(ProjectsCompanion(folderId: Value(folderId)));
    // Also move all scans in this project to the same folder
    await (_db.update(_db.scans)..where((t) => t.projectId.equals(projectId)))
        .write(ScansCompanion(folderId: Value(folderId)));
  }

  Future<void> deleteProjects(List<int> ids) async {
    for (final id in ids) {
      await deleteProject(id);
    }
  }

  Future<void> moveProjectsToFolder(List<int> ids, int? folderId) async {
    for (final id in ids) {
      await moveProjectToFolder(id, folderId);
    }
  }

  Future<List<Project>> getProjectsByFolder(int folderId) async {
    final rows = await (_db.select(_db.projects)
          ..where((t) => t.folderId.equals(folderId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();

    final result = <Project>[];
    for (final row in rows) {
      final scanCount = await _countScans(row.id);
      final firstScan = await _getFirstScan(row.id);
      result.add(Project(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        scanCount: scanCount,
        folderId: row.folderId,
        scans: firstScan != null ? [firstScan] : const [],
      ));
    }
    return result;
  }

  Future<int> _countScans(int projectId) async {
    final count = _db.scans.id.count();
    final query = _db.selectOnly(_db.scans)
      ..addColumns([count])
      ..where(_db.scans.projectId.equals(projectId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<ScanResult?> _getFirstScan(int projectId) async {
    final scans = await (_db.select(_db.scans)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
          ..limit(1))
        .get();
    if (scans.isEmpty) return null;
    final s = scans.first;
    return ScanResult(
      id: s.id.toString(),
      imagePath: s.imagePath,
      extractedText: s.extractedText,
      textBlocks: const [],
      createdAt: s.createdAt,
    );
  }
}
