import 'dart:io';

import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/image_encryption_service.dart';

class ScanRepository {
  final AppDatabase _db;
  final ImageEncryptionService? _encryptionService;

  ScanRepository(this._db, {ImageEncryptionService? encryptionService})
      : _encryptionService = encryptionService;

  Future<int> saveScan(ScanResult result,
      {int? projectId, int? pageOrder}) async {
    var imagePath = result.imagePath;

    // Encrypt image if encryption service is available and file isn't already encrypted
    if (_encryptionService != null &&
        !ImageEncryptionService.isEncrypted(imagePath)) {
      final file = File(imagePath);
      if (await file.exists()) {
        imagePath = await _encryptionService.encryptExistingFile(imagePath);
      }
    }

    return _db.into(_db.scans).insert(
          ScansCompanion.insert(
            imagePath: imagePath,
            extractedText: Value(result.extractedText),
            scanType: Value(result.scanType.name),
            createdAt: result.createdAt,
            projectId: projectId != null
                ? Value(projectId)
                : const Value.absent(),
            tags: const Value.absent(),
            pageOrder: Value(pageOrder ?? 0),
          ),
        );
  }

  Future<List<ScanResult>> getAllScans({int? excludeFolderId}) async {
    final query = _db.select(_db.scans)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (excludeFolderId != null) {
      query.where(
          (t) => t.folderId.isNull() | t.folderId.equals(excludeFolderId).not());
    }
    final rows = await query.get();
    return rows.map(_toScanResult).toList();
  }

  Stream<List<ScanResult>> watchAllScans({int? excludeFolderId}) {
    final query = _db.select(_db.scans)
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (excludeFolderId != null) {
      query.where(
          (t) => t.folderId.isNull() | t.folderId.equals(excludeFolderId).not());
    }
    return query.watch().map((rows) => rows.map(_toScanResult).toList());
  }

  Future<List<ScanResult>> getScansByProject(int projectId) async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.pageOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
    return rows.map(_toScanResult).toList();
  }

  Future<void> reorderScans(int projectId, List<int> scanIds) async {
    await _db.transaction(() async {
      for (int i = 0; i < scanIds.length; i++) {
        await (_db.update(_db.scans)
              ..where((t) => t.id.equals(scanIds[i])))
            .write(ScansCompanion(pageOrder: Value(i)));
      }
    });
  }

  Future<int> getNextPageOrder(int projectId) async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([(t) => OrderingTerm.desc(t.pageOrder)])
          ..limit(1))
        .get();
    if (rows.isEmpty) return 0;
    return rows.first.pageOrder + 1;
  }

  Future<ScanResult?> getScanById(int id) async {
    final row = await (_db.select(_db.scans)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toScanResult(row);
  }

  Future<void> updateScanText(int id, String text) async {
    await (_db.update(_db.scans)..where((t) => t.id.equals(id)))
        .write(ScansCompanion(extractedText: Value(text)));
  }

  Future<void> deleteScan(int id) async {
    final scan = await getScanById(id);
    if (scan != null) {
      final file = File(scan.imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await (_db.delete(_db.scans)..where((t) => t.id.equals(id))).go();
  }

  Future<void> deleteByProject(int projectId) async {
    final scans = await getScansByProject(projectId);
    for (final scan in scans) {
      final file = File(scan.imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await (_db.delete(_db.scans)
          ..where((t) => t.projectId.equals(projectId)))
        .go();
  }

  /// Search scans by extracted text, tags, and scan type.
  Future<List<ScanResult>> searchScans(String query,
      {int? excludeFolderId, int? onlyFolderId}) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final select = _db.select(_db.scans)
      ..where((t) =>
          t.extractedText.like('%$q%') |
          t.tags.like('%$q%') |
          t.scanType.like('%$q%'))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (onlyFolderId != null) {
      select.where((t) => t.folderId.equals(onlyFolderId));
    } else if (excludeFolderId != null) {
      select.where(
          (t) => t.folderId.isNull() | t.folderId.equals(excludeFolderId).not());
    }
    final rows = await select.get();
    return rows.map(_toScanResult).toList();
  }

  Future<List<ScanResult>> getScansByFolder(int folderId) async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.folderId.equals(folderId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return rows.map(_toScanResult).toList();
  }

  /// Returns scans in a folder that are NOT part of any project (standalone scans).
  Future<List<ScanResult>> getStandaloneScansByFolder(int folderId) async {
    final rows = await (_db.select(_db.scans)
          ..where(
              (t) => t.folderId.equals(folderId) & t.projectId.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return rows.map(_toScanResult).toList();
  }

  Future<List<ScanResult>> getScansByTag(String tag,
      {int? excludeFolderId}) async {
    final select = _db.select(_db.scans)
      ..where((t) => t.tags.like('%$tag%'))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (excludeFolderId != null) {
      select.where(
          (t) => t.folderId.isNull() | t.folderId.equals(excludeFolderId).not());
    }
    final rows = await select.get();
    // Filter more precisely to avoid partial matches
    return rows
        .where((r) => _getTags(r.tags).contains(tag))
        .map(_toScanResult)
        .toList();
  }

  Future<void> addTag(int scanId, String tag) async {
    final scan = await (_db.select(_db.scans)
          ..where((t) => t.id.equals(scanId)))
        .getSingleOrNull();
    if (scan == null) return;

    final existing = _getTags(scan.tags);
    if (existing.contains(tag)) return;
    existing.add(tag);

    await (_db.update(_db.scans)..where((t) => t.id.equals(scanId)))
        .write(ScansCompanion(tags: Value(existing.join(','))));
  }

  Future<void> removeTag(int scanId, String tag) async {
    final scan = await (_db.select(_db.scans)
          ..where((t) => t.id.equals(scanId)))
        .getSingleOrNull();
    if (scan == null) return;

    final existing = _getTags(scan.tags);
    existing.remove(tag);

    await (_db.update(_db.scans)..where((t) => t.id.equals(scanId))).write(
      ScansCompanion(
          tags: Value(existing.isEmpty ? null : existing.join(','))),
    );
  }

  Future<Set<String>> getAllTags() async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.tags.isNotNull()))
        .get();
    final tags = <String>{};
    for (final row in rows) {
      tags.addAll(_getTags(row.tags));
    }
    return tags;
  }

  List<String> _getTags(String? tagsStr) {
    if (tagsStr == null || tagsStr.isEmpty) return [];
    return tagsStr.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
  }

  ScanResult _toScanResult(Scan row) {
    return ScanResult(
      id: row.id.toString(),
      imagePath: row.imagePath,
      extractedText: row.extractedText,
      textBlocks: const [],
      createdAt: row.createdAt,
      scanType: ScanType.values.firstWhere(
        (e) => e.name == row.scanType,
        orElse: () => ScanType.document,
      ),
      projectId: row.projectId,
    );
  }
}
