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
  IntColumn get folderId =>
      integer().nullable().references(Folders, #id)();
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
  IntColumn get folderId =>
      integer().nullable().references(Folders, #id)();
  TextColumn get tags => text().nullable()();
  IntColumn get pageOrder => integer().withDefault(const Constant(0))();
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
  TextColumn get currency =>
      text().withDefault(const Constant('\$'))();
}

class ReceiptItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get receiptId => integer().references(Receipts, #id)();
  TextColumn get itemName => text()();
  RealColumn get itemPrice => real()();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
}

class Folders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get iconCodePoint =>
      integer().withDefault(const Constant(0xe2c7))(); // Icons.folder
  IntColumn get colorValue =>
      integer().withDefault(const Constant(0xFF6750A4))();
  BoolColumn get isDefault =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isVault =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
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

@DriftDatabase(
    tables: [Projects, Scans, Receipts, ReceiptItems, Contacts, Folders])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _insertDefaultFolders();
          await _insertVaultFolder();
        },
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
          if (from < 5) {
            await m.createTable(folders);
            if (!await _columnExists('scans', 'folder_id')) {
              await customStatement(
                'ALTER TABLE scans ADD COLUMN folder_id INTEGER REFERENCES folders(id)',
              );
            }
            await _insertDefaultFolders();
          }
          if (from < 6) {
            if (!await _columnExists('folders', 'is_vault')) {
              await customStatement(
                'ALTER TABLE folders ADD COLUMN is_vault BOOLEAN NOT NULL DEFAULT 0',
              );
            }
            await _insertVaultFolder();
          }
          if (from < 7) {
            if (!await _columnExists('scans', 'page_order')) {
              await customStatement(
                'ALTER TABLE scans ADD COLUMN page_order INTEGER NOT NULL DEFAULT 0',
              );
            }
          }
          if (from < 8) {
            // Remove duplicate default folders, keeping the one with lowest id
            await customStatement('''
              DELETE FROM folders WHERE id NOT IN (
                SELECT MIN(id) FROM folders GROUP BY name
              )
            ''');
          }
          if (from < 9) {
            if (!await _columnExists('projects', 'folder_id')) {
              await customStatement(
                'ALTER TABLE projects ADD COLUMN folder_id INTEGER REFERENCES folders(id)',
              );
            }
          }
          if (from < 10) {
            if (!await _columnExists('receipts', 'currency')) {
              await customStatement(
                "ALTER TABLE receipts ADD COLUMN currency TEXT NOT NULL DEFAULT '\$'",
              );
            }
          }
        },
      );

  Future<bool> _columnExists(String table, String column) async {
    final result = await customSelect(
      "SELECT COUNT(*) AS cnt FROM pragma_table_info('$table') WHERE name = '$column'",
    ).getSingle();
    return result.read<int>('cnt') > 0;
  }

  Future<void> _insertDefaultFolders() async {
    final existing = await customSelect(
      "SELECT COUNT(*) AS cnt FROM folders WHERE is_default = 1 AND is_vault = 0",
    ).getSingle();
    if (existing.read<int>('cnt') > 0) return;

    final now = DateTime.now();
    final defaults = [
      ('All Scans', 0xe873, 0xFF6750A4), // Icons.select_all
      ('Documents', 0xe24d, 0xFF1E88E5), // Icons.description
      ('Receipts', 0xf575, 0xFF43A047), // Icons.receipt_long
      ('Cards', 0xef38, 0xFFFB8C00), // Icons.contact_page
    ];
    for (final (name, icon, color) in defaults) {
      await into(folders).insert(FoldersCompanion.insert(
        name: name,
        iconCodePoint: Value(icon),
        colorValue: Value(color),
        isDefault: const Value(true),
        createdAt: now,
      ));
    }
  }

  Future<void> _insertVaultFolder() async {
    final existing = await customSelect(
      "SELECT COUNT(*) AS cnt FROM folders WHERE is_vault = 1",
    ).getSingle();
    if (existing.read<int>('cnt') > 0) return;

    await into(folders).insert(FoldersCompanion.insert(
      name: 'Vault',
      iconCodePoint: const Value(0xe897), // Icons.lock
      colorValue: const Value(0xFFE53935), // Red
      isDefault: const Value(true),
      isVault: const Value(true),
      createdAt: DateTime.now(),
    ));
  }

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
