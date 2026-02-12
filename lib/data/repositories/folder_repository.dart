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

    final result = <Folder>[];
    for (final row in rows) {
      final count = await _countScans(row.id);
      result.add(_toFolder(row, count));
    }
    return result;
  }

  Stream<List<Folder>> watchAllFolders() {
    final folderStream = (_db.select(_db.folders)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();

    return folderStream.asyncMap((rows) async {
      final result = <Folder>[];
      for (final row in rows) {
        final count = await _countScans(row.id);
        result.add(_toFolder(row, count));
      }
      return result;
    });
  }

  Future<Folder?> getFolderById(int id) async {
    final row = await (_db.select(_db.folders)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    final count = await _countScans(row.id);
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

  Future<int> _countScans(int folderId) async {
    final count = _db.scans.id.count();
    final query = _db.selectOnly(_db.scans)
      ..addColumns([count])
      ..where(_db.scans.folderId.equals(folderId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<Folder?> getVaultFolder() async {
    final row = await (_db.select(_db.folders)
          ..where((t) => t.isVault.equals(true)))
        .getSingleOrNull();
    if (row == null) return null;
    final count = await _countScans(row.id);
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
