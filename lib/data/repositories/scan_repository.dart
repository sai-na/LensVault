import 'dart:io';

import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

class ScanRepository {
  final AppDatabase _db;

  ScanRepository(this._db);

  Future<int> saveScan(ScanResult result, {int? projectId}) {
    return _db.into(_db.scans).insert(
          ScansCompanion.insert(
            imagePath: result.imagePath,
            extractedText: Value(result.extractedText),
            scanType: Value(result.scanType.name),
            createdAt: result.createdAt,
            projectId: projectId != null
                ? Value(projectId)
                : const Value.absent(),
            tags: const Value.absent(),
          ),
        );
  }

  Future<List<ScanResult>> getAllScans() async {
    final rows = await (_db.select(_db.scans)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return rows.map(_toScanResult).toList();
  }

  Stream<List<ScanResult>> watchAllScans() {
    return (_db.select(_db.scans)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch()
        .map((rows) => rows.map(_toScanResult).toList());
  }

  Future<List<ScanResult>> getScansByProject(int projectId) async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    return rows.map(_toScanResult).toList();
  }

  Future<ScanResult?> getScanById(int id) async {
    final row = await (_db.select(_db.scans)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toScanResult(row);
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

  Future<List<ScanResult>> searchScans(String query) async {
    final rows = await (_db.select(_db.scans)
          ..where((t) => t.extractedText.like('%$query%'))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    return rows.map(_toScanResult).toList();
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
    );
  }
}
