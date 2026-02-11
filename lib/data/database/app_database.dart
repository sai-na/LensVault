import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';

part 'app_database.g.dart';

class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
}

class Scans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get imagePath => text()();
  TextColumn get extractedText => text().withDefault(const Constant(''))();
  TextColumn get scanType =>
      text().withDefault(const Constant('document'))();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get projectId =>
      integer().nullable().references(Projects, #id)();
  TextColumn get tags => text().nullable()();
}

@DriftDatabase(tables: [Projects, Scans])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(projects);
            // Rename folderId to projectId
            await customStatement(
              'ALTER TABLE scans RENAME COLUMN folder_id TO project_id',
            );
          }
        },
      );

  static Future<AppDatabase> create(String encryptionKey) async {
    return AppDatabase(await _openConnection(encryptionKey));
  }

  /// Creates an in-memory database for testing (no encryption).
  factory AppDatabase.forTesting() {
    return AppDatabase(NativeDatabase.memory());
  }

  static Future<LazyDatabase> _openConnection(String encryptionKey) async {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'lens_vault.db'));

      // Apply SQLCipher library override before opening
      await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
      open.overrideFor(OperatingSystem.android, openCipherOnAndroid);

      return NativeDatabase.createInBackground(
        file,
        isolateSetup: () {
          open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
        },
        setup: (db) {
          db.execute("PRAGMA key = '$encryptionKey'");
        },
      );
    });
  }
}
