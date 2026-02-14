import 'package:flutter/material.dart';
import 'package:lens_vault/services/clipboard_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/services/receipt_parser.dart';

class ReceiptViewScreen extends ConsumerStatefulWidget {
  final ScanResult? scanResult;
  final Receipt? existingReceipt;

  const ReceiptViewScreen({super.key, this.scanResult, this.existingReceipt})
      : assert(scanResult != null || existingReceipt != null);

  @override
  ConsumerState<ReceiptViewScreen> createState() => _ReceiptViewScreenState();
}

class _ReceiptViewScreenState extends ConsumerState<ReceiptViewScreen> {
  late Receipt _receipt;
  late TextEditingController _storeController;
  late TextEditingController _dateController;
  late TextEditingController _subtotalController;
  late TextEditingController _taxController;
  late TextEditingController _totalController;
  late List<_ItemControllers> _itemControllers;
  ReceiptCategory _selectedCategory = ReceiptCategory.other;
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingReceipt != null) {
      _receipt = widget.existingReceipt!;
    } else {
      final parser = ReceiptParser();
      _receipt = parser.parseReceipt(widget.scanResult!.extractedText);
    }

    _storeController = TextEditingController(text: _receipt.storeName);
    _dateController = TextEditingController(
      text: _receipt.date != null
          ? '${_receipt.date!.month}/${_receipt.date!.day}/${_receipt.date!.year}'
          : '',
    );
    _subtotalController = TextEditingController(
      text: _receipt.subtotal?.toStringAsFixed(2) ?? '',
    );
    _taxController = TextEditingController(
      text: _receipt.tax?.toStringAsFixed(2) ?? '',
    );
    _totalController = TextEditingController(
      text: _receipt.total?.toStringAsFixed(2) ?? '',
    );
    _selectedCategory = _receipt.category;

    _itemControllers = _receipt.items
        .map((item) => _ItemControllers(
              name: TextEditingController(text: item.name),
              price: TextEditingController(
                  text: item.price.toStringAsFixed(2)),
              quantity: TextEditingController(text: item.quantity.toString()),
            ))
        .toList();
  }

  @override
  void dispose() {
    _storeController.dispose();
    _dateController.dispose();
    _subtotalController.dispose();
    _taxController.dispose();
    _totalController.dispose();
    for (final ic in _itemControllers) {
      ic.dispose();
    }
    super.dispose();
  }

  Receipt _buildReceipt() {
    final items = _itemControllers
        .map((ic) => ReceiptItem(
              name: ic.name.text.trim(),
              price: double.tryParse(ic.price.text) ?? 0,
              quantity: int.tryParse(ic.quantity.text) ?? 1,
            ))
        .where((item) => item.name.isNotEmpty)
        .toList();

    return Receipt(
      id: _receipt.id,
      scanId: _receipt.scanId,
      storeName: _storeController.text.trim(),
      date: _parseDate(_dateController.text),
      items: items,
      subtotal: double.tryParse(_subtotalController.text),
      tax: double.tryParse(_taxController.text),
      total: double.tryParse(_totalController.text),
      category: _selectedCategory,
      currency: _receipt.currency,
    );
  }

  DateTime? _parseDate(String text) {
    if (text.isEmpty) return null;
    final parts = text.split(RegExp(r'[/\-.]'));
    if (parts.length != 3) return null;
    try {
      final m = int.parse(parts[0]);
      final d = int.parse(parts[1]);
      var y = int.parse(parts[2]);
      if (y < 100) y += 2000;
      return DateTime(y, m, d);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveReceipt() async {
    final receipt = _buildReceipt();
    final receiptRepo = await ref.read(receiptRepositoryProvider.future);
    if (!mounted) return;

    if (widget.existingReceipt != null && widget.existingReceipt!.id != null) {
      // Editing an existing receipt
      final updated = receipt.copyWith(
        id: widget.existingReceipt!.id,
        scanId: widget.existingReceipt!.scanId,
      );
      await receiptRepo.updateReceipt(updated);
    } else {
      // New receipt from scan
      final scanRepo = await ref.read(scanRepositoryProvider.future);
      if (!mounted) return;

      int scanId;
      final existingId = widget.scanResult!.id;
      final parsedId = int.tryParse(existingId);
      if (parsedId != null && parsedId > 0) {
        scanId = parsedId;
      } else {
        scanId = await scanRepo.saveScan(widget.scanResult!);
      }

      await receiptRepo.saveOrUpdateReceipt(receipt, scanId: scanId);
    }

    if (!mounted) return;
    setState(() => _isSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isSaved ? 'Receipt updated' : 'Receipt saved'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _copyAsText() async {
    final receipt = _buildReceipt();
    final buffer = StringBuffer();
    buffer.writeln(receipt.storeName);
    if (receipt.date != null) {
      buffer.writeln(
          '${receipt.date!.month}/${receipt.date!.day}/${receipt.date!.year}');
    }
    buffer.writeln();
    for (final item in receipt.items) {
      final qty = item.quantity > 1 ? '${item.quantity}x ' : '';
      buffer.writeln('$qty${item.name}  \$${item.price.toStringAsFixed(2)}');
    }
    buffer.writeln();
    if (receipt.subtotal != null) {
      buffer.writeln('Subtotal: \$${receipt.subtotal!.toStringAsFixed(2)}');
    }
    if (receipt.tax != null) {
      buffer.writeln('Tax: \$${receipt.tax!.toStringAsFixed(2)}');
    }
    if (receipt.total != null) {
      buffer.writeln('Total: \$${receipt.total!.toStringAsFixed(2)}');
    }

    final msg =
        await ClipboardService.copyWithAutoClear(buffer.toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addItem() {
    setState(() {
      _itemControllers.add(_ItemControllers(
        name: TextEditingController(),
        price: TextEditingController(),
        quantity: TextEditingController(text: '1'),
      ));
    });
  }

  void _removeItem(int index) {
    setState(() {
      _itemControllers[index].dispose();
      _itemControllers.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Receipt Details'),
        actions: [
          IconButton(
            key: const ValueKey('copy_receipt'),
            icon: const Icon(Icons.copy),
            tooltip: 'Copy as text',
            onPressed: _copyAsText,
          ),
          IconButton(
            key: const ValueKey('save_receipt'),
            icon: Icon(_isSaved ? Icons.check : Icons.save),
            tooltip: _isSaved ? 'Saved' : 'Save receipt',
            onPressed: _isSaved ? null : _saveReceipt,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Store Name
            TextField(
              key: const ValueKey('store_field'),
              controller: _storeController,
              decoration: InputDecoration(
                labelText: 'Store Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.store),
              ),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),

            // Date & Category row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('date_field'),
                    controller: _dateController,
                    decoration: InputDecoration(
                      labelText: 'Date (MM/DD/YYYY)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.calendar_today),
                    ),
                    keyboardType: TextInputType.datetime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Category chips
            Text('Category', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: ReceiptCategory.values.map((cat) {
                final isSelected = cat == _selectedCategory;
                return ChoiceChip(
                  key: ValueKey('category_${cat.name}'),
                  label: Text(_categoryLabel(cat)),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedCategory = cat);
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Items header
            Row(
              children: [
                Text('Items', style: theme.textTheme.titleSmall),
                const Spacer(),
                TextButton.icon(
                  key: const ValueKey('add_item'),
                  onPressed: _addItem,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Item'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Items list
            if (_itemControllers.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No items detected',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ...List.generate(_itemControllers.length, (i) {
                return _buildItemRow(i, theme);
              }),

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),

            // Totals
            _buildTotalRow('Subtotal', _subtotalController, 'subtotal_field'),
            const SizedBox(height: 8),
            _buildTotalRow('Tax', _taxController, 'tax_field'),
            const SizedBox(height: 8),
            _buildTotalRow('Total', _totalController, 'total_field',
                isBold: true),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildItemRow(int index, ThemeData theme) {
    final ic = _itemControllers[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: ic.name,
              decoration: InputDecoration(
                hintText: 'Item name',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 70,
            child: TextField(
              controller: ic.price,
              decoration: InputDecoration(
                hintText: '0.00',
                prefixText: '\$ ',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            onPressed: () => _removeItem(index),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(
      String label, TextEditingController controller, String key,
      {bool isBold = false}) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          label,
          style: isBold
              ? theme.textTheme.titleSmall
              : theme.textTheme.bodyMedium,
        ),
        const Spacer(),
        SizedBox(
          width: 100,
          child: TextField(
            key: ValueKey(key),
            controller: controller,
            decoration: InputDecoration(
              prefixText: '\$ ',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.right,
            style: isBold
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  String _categoryLabel(ReceiptCategory cat) {
    switch (cat) {
      case ReceiptCategory.groceries:
        return 'Groceries';
      case ReceiptCategory.dining:
        return 'Dining';
      case ReceiptCategory.gas:
        return 'Gas';
      case ReceiptCategory.medical:
        return 'Medical';
      case ReceiptCategory.office:
        return 'Office';
      case ReceiptCategory.shopping:
        return 'Shopping';
      case ReceiptCategory.other:
        return 'Other';
    }
  }
}

class _ItemControllers {
  final TextEditingController name;
  final TextEditingController price;
  final TextEditingController quantity;

  _ItemControllers({
    required this.name,
    required this.price,
    required this.quantity,
  });

  void dispose() {
    name.dispose();
    price.dispose();
    quantity.dispose();
  }
}
