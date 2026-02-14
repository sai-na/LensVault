import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart'
    hide Receipt, ReceiptItem;
import 'package:lens_vault/domain/entities/receipt.dart';

class ReceiptRepository {
  final AppDatabase _db;

  ReceiptRepository(this._db);

  Future<int> saveReceipt(Receipt receipt, {int? scanId}) async {
    final receiptId = await _db.into(_db.receipts).insert(
          ReceiptsCompanion.insert(
            scanId: scanId ?? receipt.scanId ?? 0,
            storeName: Value(receipt.storeName),
            receiptDate: Value(receipt.date),
            subtotal: Value(receipt.subtotal),
            tax: Value(receipt.tax),
            total: Value(receipt.total),
            category: Value(receipt.category.name),
            currency: Value(receipt.currency),
          ),
        );

    for (final item in receipt.items) {
      await _db.into(_db.receiptItems).insert(
            ReceiptItemsCompanion.insert(
              receiptId: receiptId,
              itemName: item.name,
              itemPrice: item.price,
              quantity: Value(item.quantity),
            ),
          );
    }

    return receiptId;
  }

  /// Upsert: saves a new receipt or updates existing one for the same scan.
  Future<int> saveOrUpdateReceipt(Receipt receipt, {int? scanId}) async {
    final effectiveScanId = scanId ?? receipt.scanId ?? 0;

    // Check if receipt already exists for this scan
    final existing = await getReceiptByScanId(effectiveScanId);
    if (existing != null) {
      final updated =
          receipt.copyWith(id: existing.id, scanId: effectiveScanId);
      await updateReceipt(updated);
      return existing.id!;
    }

    return saveReceipt(receipt, scanId: scanId);
  }

  Future<Receipt?> getReceiptByScanId(int scanId) async {
    final row = await (_db.select(_db.receipts)
          ..where((r) => r.scanId.equals(scanId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _toReceipt(row);
  }

  Future<Receipt?> getReceiptById(int id) async {
    final row = await (_db.select(_db.receipts)
          ..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    return _toReceipt(row);
  }

  Future<List<Receipt>> getAllReceipts() async {
    final rows = await (_db.select(_db.receipts)
          ..orderBy([(r) => OrderingTerm.desc(r.receiptDate)]))
        .get();
    return Future.wait(rows.map(_toReceipt));
  }

  Future<void> deleteReceipt(int id) async {
    await (_db.delete(_db.receiptItems)
          ..where((i) => i.receiptId.equals(id)))
        .go();
    await (_db.delete(_db.receipts)..where((r) => r.id.equals(id))).go();
  }

  Future<void> updateReceipt(Receipt receipt) async {
    if (receipt.id == null) return;

    await (_db.update(_db.receipts)..where((r) => r.id.equals(receipt.id!)))
        .write(
      ReceiptsCompanion(
        storeName: Value(receipt.storeName),
        receiptDate: Value(receipt.date),
        subtotal: Value(receipt.subtotal),
        tax: Value(receipt.tax),
        total: Value(receipt.total),
        category: Value(receipt.category.name),
        currency: Value(receipt.currency),
      ),
    );

    // Replace items: delete old, insert new
    await (_db.delete(_db.receiptItems)
          ..where((i) => i.receiptId.equals(receipt.id!)))
        .go();

    for (final item in receipt.items) {
      await _db.into(_db.receiptItems).insert(
            ReceiptItemsCompanion.insert(
              receiptId: receipt.id!,
              itemName: item.name,
              itemPrice: item.price,
              quantity: Value(item.quantity),
            ),
          );
    }
  }

  Future<Receipt> _toReceipt(dynamic row) async {
    final itemRows = await (_db.select(_db.receiptItems)
          ..where((i) => i.receiptId.equals(row.id as int)))
        .get();

    final items = itemRows
        .map((i) => ReceiptItem(
              name: i.itemName,
              price: i.itemPrice,
              quantity: i.quantity,
            ))
        .toList();

    return Receipt(
      id: row.id as int,
      scanId: row.scanId as int,
      storeName: row.storeName as String,
      date: row.receiptDate as DateTime?,
      items: items,
      subtotal: row.subtotal as double?,
      tax: row.tax as double?,
      total: row.total as double?,
      category: ReceiptCategory.values.firstWhere(
        (c) => c.name == (row.category as String),
        orElse: () => ReceiptCategory.other,
      ),
      currency: row.currency as String? ?? '\$',
    );
  }
}
