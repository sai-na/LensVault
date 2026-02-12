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

class Receipts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scanId => integer().references(Scans, #id)();
  TextColumn get storeName => text().withDefault(const Constant(''))();
  DateTimeColumn get receiptDate => dateTime().nullable()();
  RealColumn get subtotal => real().nullable()();
  RealColumn get tax => real().nullable()();
  RealColumn get total => real().nullable()();
  TextColumn get category =>
      text().withDefault(const Constant('other'))();
}

class ReceiptItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get receiptId => integer().references(Receipts, #id)();
  TextColumn get itemName => text()();
  RealColumn get itemPrice => real()();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
}

class Contacts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scanId => integer().references(Scans, #id)();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get company => text().nullable()();
  TextColumn get jobTitle => text().nullable()();
  TextColumn get website => text().nullable()();
  TextColumn get address => text().nullable()();
}

@DriftDatabase(tables: [Projects, Scans, Receipts, ReceiptItems, Contacts])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(projects);
            await customStatement(
              'ALTER TABLE scans RENAME COLUMN folder_id TO project_id',
            );
          }
          if (from < 3) {
            await m.createTable(receipts);
            await m.createTable(receiptItems);
          }
          if (from < 4) {
            await m.createTable(contacts);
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
