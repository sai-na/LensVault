import 'package:async/async.dart';
import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart'
    hide Folder;
import 'package:lens_vault/domain/entities/folder.dart';

class FolderRepository {
  final AppDatabase _db;

  FolderRepository(this._db);

  Future<int> createFolder(
    String name, {
    int iconCodePoint = 0xe2c7,
    int colorValue = 0xFF6750A4,
  }) {
    return _db.into(_db.folders).insert(
          FoldersCompanion.insert(
            name: name,
            iconCodePoint: Value(iconCodePoint),
            colorValue: Value(colorValue),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<List<Folder>> getAllFolders() async {
    final rows = await (_db.select(_db.folders)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    final counts = await _countAllItems();
    return rows.map((row) => _toFolder(row, counts[row.id] ?? 0)).toList();
  }

  Stream<List<Folder>> watchAllFolders() {
    return Stream.multi((controller) async {
      // Emit current data immediately so the UI doesn't stay on loading.
      controller.add(await getAllFolders());

      // Then watch for changes across all relevant tables.
      final combined = StreamGroup.merge([
        _db.tableUpdates(TableUpdateQuery.onTable(_db.folders)),
        _db.tableUpdates(TableUpdateQuery.onTable(_db.scans)),
        _db.tableUpdates(TableUpdateQuery.onTable(_db.projects)),
      ]);
      await for (final _ in combined) {
        controller.add(await getAllFolders());
      }
    });
  }

  Future<Folder?> getFolderById(int id) async {
    final row = await (_db.select(_db.folders)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    final count = await _countItems(row.id);
    return _toFolder(row, count);
  }

  Future<void> updateFolder(
    int id, {
    String? name,
    int? iconCodePoint,
    int? colorValue,
  }) async {
    await (_db.update(_db.folders)..where((t) => t.id.equals(id))).write(
      FoldersCompanion(
        name: name != null ? Value(name) : const Value.absent(),
        iconCodePoint:
            iconCodePoint != null ? Value(iconCodePoint) : const Value.absent(),
        colorValue:
            colorValue != null ? Value(colorValue) : const Value.absent(),
      ),
    );
  }

  Future<void> deleteFolder(int id) async {
    // Move scans from this folder to no folder (null)
    await (_db.update(_db.scans)..where((t) => t.folderId.equals(id))).write(
      const ScansCompanion(folderId: Value(null)),
    );
    await (_db.delete(_db.folders)..where((t) => t.id.equals(id))).go();
  }

  Future<void> moveScanToFolder(int scanId, int? folderId) async {
    await (_db.update(_db.scans)..where((t) => t.id.equals(scanId))).write(
      ScansCompanion(folderId: Value(folderId)),
    );
  }

  Future<void> moveBatchToFolder(List<int> scanIds, int? folderId) async {
    await (_db.update(_db.scans)
          ..where((t) => t.id.isIn(scanIds)))
        .write(ScansCompanion(folderId: Value(folderId)));
  }

  /// Counts projects + standalone scans in a single folder.
  Future<int> _countItems(int folderId) async {
    final projectCount = _db.projects.id.count();
    final projectQuery = _db.selectOnly(_db.projects)
      ..addColumns([projectCount])
      ..where(_db.projects.folderId.equals(folderId));
    final projectRow = await projectQuery.getSingle();
    final projects = projectRow.read(projectCount) ?? 0;

    final scanCount = _db.scans.id.count();
    final scanQuery = _db.selectOnly(_db.scans)
      ..addColumns([scanCount])
      ..where(
          _db.scans.folderId.equals(folderId) & _db.scans.projectId.isNull());
    final scanRow = await scanQuery.getSingle();
    final scans = scanRow.read(scanCount) ?? 0;

    return projects + scans;
  }

  /// Batch counts projects + standalone scans for ALL folders in 2 queries.
  Future<Map<int, int>> _countAllItems() async {
    final projectCounts = <int, int>{};
    final pRows = await _db
        .customSelect(
          'SELECT folder_id, COUNT(*) AS cnt FROM projects WHERE folder_id IS NOT NULL GROUP BY folder_id',
        )
        .get();
    for (final row in pRows) {
      projectCounts[row.read<int>('folder_id')] = row.read<int>('cnt');
    }

    final scanCounts = <int, int>{};
    final sRows = await _db
        .customSelect(
          'SELECT folder_id, COUNT(*) AS cnt FROM scans WHERE folder_id IS NOT NULL AND project_id IS NULL GROUP BY folder_id',
        )
        .get();
    for (final row in sRows) {
      scanCounts[row.read<int>('folder_id')] = row.read<int>('cnt');
    }

    final result = <int, int>{};
    for (final id in {...projectCounts.keys, ...scanCounts.keys}) {
      result[id] = (projectCounts[id] ?? 0) + (scanCounts[id] ?? 0);
    }
    return result;
  }

  Future<Folder?> getAllScansFolder() async {
    final row = await (_db.select(_db.folders)
          ..where(
              (t) => t.name.equals('All Scans') & t.isDefault.equals(true)))
        .getSingleOrNull();
    if (row == null) return null;
    final count = await _countItems(row.id);
    return _toFolder(row, count);
  }

  Future<Folder?> getVaultFolder() async {
    final row = await (_db.select(_db.folders)
          ..where((t) => t.isVault.equals(true)))
        .getSingleOrNull();
    if (row == null) return null;
    final count = await _countItems(row.id);
    return _toFolder(row, count);
  }

  Folder _toFolder(dynamic row, int scanCount) {
    return Folder(
      id: row.id as int,
      name: row.name as String,
      iconCodePoint: row.iconCodePoint as int,
      colorValue: row.colorValue as int,
      isDefault: row.isDefault as bool,
      isVault: row.isVault as bool,
      createdAt: row.createdAt as DateTime,
      scanCount: scanCount,
    );
  }
}
