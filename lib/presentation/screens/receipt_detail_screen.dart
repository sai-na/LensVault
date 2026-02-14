import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

class ReceiptDetailScreen extends ConsumerStatefulWidget {
  final int receiptId;

  const ReceiptDetailScreen({super.key, required this.receiptId});

  @override
  ConsumerState<ReceiptDetailScreen> createState() =>
      _ReceiptDetailScreenState();
}

class _ReceiptDetailScreenState extends ConsumerState<ReceiptDetailScreen> {
  Receipt? _receipt;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReceipt();
  }

  Future<void> _loadReceipt() async {
    final repo = await ref.read(receiptRepositoryProvider.future);
    final receipt = await repo.getReceiptById(widget.receiptId);
    if (!mounted) return;
    setState(() {
      _receipt = receipt;
      _isLoading = false;
    });
  }

  Future<void> _deleteReceipt() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Receipt'),
        content: const Text('Are you sure you want to delete this receipt?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final repo = await ref.read(receiptRepositoryProvider.future);
    await repo.deleteReceipt(widget.receiptId);
    if (!mounted) return;
    context.pop(true); // Return true to indicate deletion
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Receipt'),
        actions: [
          if (_receipt != null) ...[
            IconButton(
              key: const ValueKey('edit_receipt'),
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await context.push('/receipt', extra: _receipt!);
                _loadReceipt(); // Refresh after edit
              },
            ),
            IconButton(
              key: const ValueKey('delete_receipt'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _deleteReceipt,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _receipt == null
              ? const Center(child: Text('Receipt not found'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _buildReceiptCard(theme),
                ),
    );
  }

  Widget _buildReceiptCard(ThemeData theme) {
    final receipt = _receipt!;
    final currency = receipt.currency;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Store name
            Text(
              receipt.storeName,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),

            // Date and category
            Row(
              children: [
                if (receipt.date != null) ...[
                  Icon(Icons.calendar_today,
                      size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    '${receipt.date!.month}/${receipt.date!.day}/${receipt.date!.year}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
                Chip(
                  label: Text(
                    receipt.category.name[0].toUpperCase() +
                        receipt.category.name.substring(1),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),

            const Divider(height: 24),

            // Items
            if (receipt.items.isNotEmpty) ...[
              Text('Items', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              ...receipt.items.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        if (item.quantity > 1) ...[
                          Text(
                            '${item.quantity}x ',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(item.name,
                              style: theme.textTheme.bodyMedium),
                        ),
                        Text(
                          '$currency${item.price.toStringAsFixed(2)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )),
              const Divider(height: 24),
            ],

            // Totals
            if (receipt.subtotal != null)
              _buildTotalRow(
                  theme, 'Subtotal', '$currency${receipt.subtotal!.toStringAsFixed(2)}'),
            if (receipt.tax != null)
              _buildTotalRow(
                  theme, 'Tax', '$currency${receipt.tax!.toStringAsFixed(2)}'),
            const SizedBox(height: 4),
            _buildTotalRow(
              theme,
              'Total',
              '$currency${receipt.calculatedTotal.toStringAsFixed(2)}',
              isBold: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalRow(ThemeData theme, String label, String value,
      {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isBold ? FontWeight.bold : null,
              fontSize: isBold ? 16 : null,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: isBold ? 16 : null,
            ),
          ),
        ],
      ),
    );
  }
}
