import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/data/repositories/folder_repository.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late FolderRepository folderRepo;
  late ScanRepository scanRepo;

  setUp(() {
    db = AppDatabase.forTesting();
    folderRepo = FolderRepository(db);
    scanRepo = ScanRepository(db);
  });

  tearDown(() => db.close());

  group('FolderRepository', () {
    test('createFolder inserts and returns id', () async {
      final id = await folderRepo.createFolder('Test Folder');
      expect(id, greaterThan(0));
    });

    test('getAllFolders returns created folders with default ones', () async {
      // Default folders are created on DB init
      final defaultFolders = await folderRepo.getAllFolders();
      expect(defaultFolders.length, 5); // All Scans, Documents, Receipts, Cards, Vault

      await folderRepo.createFolder('Custom Folder');
      final allFolders = await folderRepo.getAllFolders();
      expect(allFolders.length, 6);
      expect(allFolders.last.name, 'Custom Folder');
    });

    test('getFolderById returns correct folder', () async {
      final id = await folderRepo.createFolder(
        'My Folder',
        iconCodePoint: 0xe24d,
        colorValue: 0xFF1E88E5,
      );
      final folder = await folderRepo.getFolderById(id);
      expect(folder, isNotNull);
      expect(folder!.name, 'My Folder');
      expect(folder.iconCodePoint, 0xe24d);
      expect(folder.colorValue, 0xFF1E88E5);
      expect(folder.isDefault, false);
    });

    test('updateFolder modifies fields', () async {
      final id = await folderRepo.createFolder('Original');
      await folderRepo.updateFolder(id, name: 'Updated');
      final folder = await folderRepo.getFolderById(id);
      expect(folder!.name, 'Updated');
    });

    test('deleteFolder removes folder and unlinks scans', () async {
      final folderId = await folderRepo.createFolder('To Delete');

      // Create a scan and move it to the folder
      final scanId = await scanRepo.saveScan(ScanResult(
        id: '0',
        imagePath: '/test/image.jpg',
        extractedText: 'test',
        textBlocks: [],
        createdAt: DateTime.now(),
      ));
      await folderRepo.moveScanToFolder(scanId, folderId);

      // Verify scan is in the folder
      var scans = await scanRepo.getScansByFolder(folderId);
      expect(scans.length, 1);

      // Delete folder
      await folderRepo.deleteFolder(folderId);

      // Folder should be gone
      final folder = await folderRepo.getFolderById(folderId);
      expect(folder, isNull);

      // Scan should still exist but not in any folder
      final scan = await scanRepo.getScanById(scanId);
      expect(scan, isNotNull);
    });

    test('moveScanToFolder assigns scan to folder', () async {
      final folderId = await folderRepo.createFolder('Target');
      final scanId = await scanRepo.saveScan(ScanResult(
        id: '0',
        imagePath: '/test/img.jpg',
        extractedText: 'hello',
        textBlocks: [],
        createdAt: DateTime.now(),
      ));

      await folderRepo.moveScanToFolder(scanId, folderId);
      final scans = await scanRepo.getScansByFolder(folderId);
      expect(scans.length, 1);
    });

    test('moveBatchToFolder moves multiple scans', () async {
      final folderId = await folderRepo.createFolder('Batch Target');
      final ids = <int>[];
      for (var i = 0; i < 3; i++) {
        ids.add(await scanRepo.saveScan(ScanResult(
          id: '0',
          imagePath: '/test/img$i.jpg',
          extractedText: 'scan $i',
          textBlocks: [],
          createdAt: DateTime.now(),
        )));
      }

      await folderRepo.moveBatchToFolder(ids, folderId);
      final scans = await scanRepo.getScansByFolder(folderId);
      expect(scans.length, 3);
    });

    test('scanCount reflects number of scans in folder', () async {
      final folderId = await folderRepo.createFolder('Counted');
      for (var i = 0; i < 5; i++) {
        final scanId = await scanRepo.saveScan(ScanResult(
          id: '0',
          imagePath: '/test/img$i.jpg',
          extractedText: 'text $i',
          textBlocks: [],
          createdAt: DateTime.now(),
        ));
        await folderRepo.moveScanToFolder(scanId, folderId);
      }

      final folder = await folderRepo.getFolderById(folderId);
      expect(folder!.scanCount, 5);
    });

    test('default folders are marked as isDefault', () async {
      final folders = await folderRepo.getAllFolders();
      final defaultFolders = folders.where((f) => f.isDefault).toList();
      expect(defaultFolders.length, 5);
      expect(
        defaultFolders.map((f) => f.name).toSet(),
        {'All Scans', 'Documents', 'Receipts', 'Cards', 'Vault'},
      );
    });

    test('vault folder is marked as isVault', () async {
      final folders = await folderRepo.getAllFolders();
      final vaultFolders = folders.where((f) => f.isVault).toList();
      expect(vaultFolders.length, 1);
      expect(vaultFolders.first.name, 'Vault');
      expect(vaultFolders.first.isDefault, isTrue);
    });

    test('getVaultFolder returns vault folder', () async {
      final vault = await folderRepo.getVaultFolder();
      expect(vault, isNotNull);
      expect(vault!.name, 'Vault');
      expect(vault.isVault, isTrue);
    });
  });
}
