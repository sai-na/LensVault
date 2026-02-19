import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lens_vault/domain/entities/entitlement.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';

class PremiumUpgradeScreen extends ConsumerStatefulWidget {
  const PremiumUpgradeScreen({super.key});

  @override
  ConsumerState<PremiumUpgradeScreen> createState() =>
      _PremiumUpgradeScreenState();
}

class _PremiumUpgradeScreenState extends ConsumerState<PremiumUpgradeScreen> {
  List<ProductDetails> _products = [];
  bool _isLoading = true;
  bool _isPurchasing = false;
  String? _selectedProductId;
  bool _trialAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _checkTrial();
  }

  Future<void> _checkTrial() async {
    final service = ref.read(purchaseServiceProvider);
    final used = await service.hasUsedTrial();
    if (!mounted) return;
    setState(() => _trialAvailable = !used);
  }

  Future<void> _startTrial() async {
    final service = ref.read(purchaseServiceProvider);
    final success = await service.startFreeTrial();
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('7-day free trial activated!')),
      );
      Navigator.of(context).pop();
    }
  }

  Future<void> _loadProducts() async {
    final service = ref.read(purchaseServiceProvider);
    final products = await service.queryProducts();
    if (!mounted) return;
    setState(() {
      _products = products
        ..sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
      _isLoading = false;
      // Pre-select best value (lifetime) plan
      if (_products.isNotEmpty) {
        final lifetime = _products
            .where((p) => p.id.contains('lifetime'))
            .firstOrNull;
        _selectedProductId = lifetime?.id ?? _products.last.id;
      }
    });
  }

  Future<void> _purchase() async {
    if (_selectedProductId == null) return;
    final product = _products.firstWhere((p) => p.id == _selectedProductId);

    setState(() => _isPurchasing = true);
    try {
      final service = ref.read(purchaseServiceProvider);
      await service.buyProduct(product);
    } finally {
      if (mounted) setState(() => _isPurchasing = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _isPurchasing = true);
    try {
      final service = ref.read(purchaseServiceProvider);
      await service.restorePurchases();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchases restored')),
      );
    } finally {
      if (mounted) setState(() => _isPurchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentTier =
        ref.watch(premiumTierProvider).valueOrNull ?? PurchaseTier.free;

    return Scaffold(
      appBar: AppBar(title: const Text('Go Premium')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Hero section
            Icon(
              Icons.workspace_premium,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Unlock the full LensVault experience',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Go ad-free with unlimited features, all offline.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (currentTier != PurchaseTier.free) ...[
              const SizedBox(height: 12),
              Chip(
                avatar: const Icon(Icons.check_circle, size: 18),
                label: Text(
                    'Current plan: ${currentTier.name[0].toUpperCase()}${currentTier.name.substring(1)}'),
              ),
            ],

            if (_trialAvailable && currentTier == PurchaseTier.free) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('trial_button'),
                  onPressed: _startTrial,
                  icon: const Icon(Icons.rocket_launch),
                  label: const Text('Start 7-Day Free Trial'),
                ),
              ),
              Text(
                'No payment required. Full premium access for 7 days.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],

            const SizedBox(height: 24),

            // Feature comparison
            _FeatureComparisonTable(key: const ValueKey('feature_table')),

            const SizedBox(height: 24),

            // Plan cards
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              )
            else if (_products.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_off,
                          color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Store unavailable. Connect to the internet to purchase. Your existing subscription works offline.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...List.generate(_products.length, (i) {
                final product = _products[i];
                final isSelected = _selectedProductId == product.id;
                return _PlanCard(
                  key: ValueKey('plan_${product.id}'),
                  product: product,
                  isSelected: isSelected,
                  onTap: () =>
                      setState(() => _selectedProductId = product.id),
                );
              }),

            const SizedBox(height: 16),

            // Purchase button
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('purchase_button'),
                onPressed:
                    (_selectedProductId != null && !_isPurchasing)
                        ? _purchase
                        : null,
                child: _isPurchasing
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : Text(
                        _selectedProductId == 'lifetime'
                            ? 'Purchase'
                            : 'Subscribe',
                      ),
              ),
            ),

            const SizedBox(height: 8),

            // Restore
            TextButton(
              key: const ValueKey('restore_button'),
              onPressed: _isPurchasing ? null : _restore,
              child: const Text('Already purchased? Restore'),
            ),

            const SizedBox(height: 16),

            // Legal
            Text(
              'Subscriptions auto-renew unless cancelled at least 24 hours before the end of the current period. You can manage subscriptions in your Google Play settings.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureComparisonTable extends StatelessWidget {
  const _FeatureComparisonTable({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final features = [
      ('Document scanning', true, true, true),
      ('OCR text extraction', true, true, true),
      ('Ad-free experience', false, true, true),
      ('Unlimited folders', false, true, true),
      ('Batch scanning', false, true, true),
      ('Advanced export', false, false, true),
      ('Priority support', false, false, true),
    ];

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(2.5),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1.2),
        3: FlexColumnWidth(1),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)),
          ),
          children: [
            _headerCell('Feature', theme),
            _headerCell('Free', theme),
            _headerCell('Premium', theme),
            _headerCell('Pro', theme),
          ],
        ),
        ...features.map(
          (f) => TableRow(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text(f.$1, style: theme.textTheme.bodySmall),
              ),
              _checkCell(f.$2, theme),
              _checkCell(f.$3, theme),
              _checkCell(f.$4, theme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerCell(String text, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        textAlign: text == 'Feature' ? TextAlign.start : TextAlign.center,
      ),
    );
  }

  Widget _checkCell(bool has, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Icon(
        has ? Icons.check_circle : Icons.remove_circle_outline,
        size: 18,
        color: has
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final ProductDetails product;
  final bool isSelected;
  final VoidCallback onTap;

  const _PlanCard({
    super.key,
    required this.product,
    required this.isSelected,
    required this.onTap,
  });

  String get _period {
    if (product.id.contains('yearly')) return '/year';
    if (product.id.contains('monthly')) return '/month';
    return ' one-time';
  }

  String? get _badge {
    if (product.id.contains('yearly')) return 'Save 33%';
    if (product.id == 'lifetime') return 'Best Value';
    return null;
  }

  String get _planName {
    switch (product.id) {
      case 'premium_monthly':
        return 'Premium Monthly';
      case 'premium_yearly':
        return 'Premium Yearly';
      case 'pro_monthly':
        return 'Pro Monthly';
      case 'lifetime':
        return 'Lifetime';
      default:
        return product.title;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isSelected
              ? BorderSide(color: theme.colorScheme.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(_planName,
                              style: theme.textTheme.titleSmall),
                          if (_badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _badge!,
                                style:
                                    theme.textTheme.labelSmall?.copyWith(
                                  color: theme
                                      .colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        product.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${product.price}$_period',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
