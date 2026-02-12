import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart'
    hide Receipt, ReceiptItem;
import 'package:lens_vault/data/repositories/receipt_repository.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late ReceiptRepository receiptRepo;
  late ScanRepository scanRepo;

  setUp(() {
    db = AppDatabase.forTesting();
    scanRepo = ScanRepository(db);
    receiptRepo = ReceiptRepository(db);
  });

  tearDown(() => db.close());

  Future<int> createScan() async {
    return scanRepo.saveScan(
      ScanResult(
        id: '0',
        imagePath: '/tmp/receipt.jpg',
        extractedText: 'STORE\nItem \$5.00\nTotal \$5.00',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
        scanType: ScanType.receipt,
      ),
    );
  }

  group('ReceiptRepository', () {
    test('saveReceipt inserts receipt and items', () async {
      final scanId = await createScan();
      final receipt = Receipt(
        storeName: 'Test Store',
        date: DateTime(2026, 1, 15),
        items: const [
          ReceiptItem(name: 'Milk', price: 3.49),
          ReceiptItem(name: 'Bread', price: 2.99, quantity: 2),
        ],
        subtotal: 9.47,
        tax: 0.57,
        total: 10.04,
        category: ReceiptCategory.groceries,
      );

      final id = await receiptRepo.saveReceipt(receipt, scanId: scanId);
      expect(id, greaterThan(0));

      final saved = await receiptRepo.getReceiptById(id);
      expect(saved, isNotNull);
      expect(saved!.storeName, 'Test Store');
      expect(saved.items, hasLength(2));
      expect(saved.items[0].name, 'Milk');
      expect(saved.items[1].quantity, 2);
      expect(saved.total, 10.04);
      expect(saved.category, ReceiptCategory.groceries);
    });

    test('getReceiptByScanId returns correct receipt', () async {
      final scanId = await createScan();
      await receiptRepo.saveReceipt(
        const Receipt(
          storeName: 'My Shop',
          total: 25.00,
        ),
        scanId: scanId,
      );

      final result = await receiptRepo.getReceiptByScanId(scanId);
      expect(result, isNotNull);
      expect(result!.storeName, 'My Shop');
      expect(result.scanId, scanId);
    });

    test('getAllReceipts returns all saved receipts', () async {
      final scanId1 = await createScan();
      final scanId2 = await createScan();

      await receiptRepo.saveReceipt(
        const Receipt(storeName: 'Store A', total: 10.00),
        scanId: scanId1,
      );
      await receiptRepo.saveReceipt(
        const Receipt(storeName: 'Store B', total: 20.00),
        scanId: scanId2,
      );

      final all = await receiptRepo.getAllReceipts();
      expect(all, hasLength(2));
    });

    test('deleteReceipt removes receipt and items', () async {
      final scanId = await createScan();
      final id = await receiptRepo.saveReceipt(
        const Receipt(
          storeName: 'Delete Me',
          items: [ReceiptItem(name: 'Item', price: 1.00)],
        ),
        scanId: scanId,
      );

      await receiptRepo.deleteReceipt(id);

      final result = await receiptRepo.getReceiptById(id);
      expect(result, isNull);
    });

    test('updateReceipt modifies fields and replaces items', () async {
      final scanId = await createScan();
      final id = await receiptRepo.saveReceipt(
        const Receipt(
          storeName: 'Old Name',
          items: [ReceiptItem(name: 'Old Item', price: 1.00)],
          total: 1.00,
        ),
        scanId: scanId,
      );

      final saved = await receiptRepo.getReceiptById(id);
      final updated = saved!.copyWith(
        storeName: 'New Name',
        items: const [
          ReceiptItem(name: 'New Item A', price: 5.00),
          ReceiptItem(name: 'New Item B', price: 3.00),
        ],
        total: 8.00,
      );
      await receiptRepo.updateReceipt(updated);

      final result = await receiptRepo.getReceiptById(id);
      expect(result!.storeName, 'New Name');
      expect(result.items, hasLength(2));
      expect(result.items[0].name, 'New Item A');
      expect(result.total, 8.00);
    });
  });
}
