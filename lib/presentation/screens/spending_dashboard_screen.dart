import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

enum _DateRange { month, threeMonths, sixMonths, year, all }

class SpendingDashboardScreen extends ConsumerStatefulWidget {
  const SpendingDashboardScreen({super.key});

  @override
  ConsumerState<SpendingDashboardScreen> createState() =>
      _SpendingDashboardScreenState();
}

class _SpendingDashboardScreenState
    extends ConsumerState<SpendingDashboardScreen> {
  _DateRange _selectedRange = _DateRange.threeMonths;
  List<Receipt> _allReceipts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReceipts();
  }

  Future<void> _loadReceipts() async {
    final repo = await ref.read(receiptRepositoryProvider.future);
    final receipts = await repo.getAllReceipts();
    if (!mounted) return;
    setState(() {
      _allReceipts = receipts;
      _isLoading = false;
    });
  }

  List<Receipt> get _filteredReceipts {
    if (_selectedRange == _DateRange.all) return _allReceipts;
    final now = DateTime.now();
    final cutoff = switch (_selectedRange) {
      _DateRange.month => DateTime(now.year, now.month - 1, now.day),
      _DateRange.threeMonths => DateTime(now.year, now.month - 3, now.day),
      _DateRange.sixMonths => DateTime(now.year, now.month - 6, now.day),
      _DateRange.year => DateTime(now.year - 1, now.month, now.day),
      _DateRange.all => DateTime(2000),
    };
    return _allReceipts
        .where((r) => r.date != null && r.date!.isAfter(cutoff))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Spending Dashboard')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _allReceipts.isEmpty
              ? _EmptyState(key: const ValueKey('empty_state'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDateFilter(theme),
                      const SizedBox(height: 16),
                      _buildSummaryCard(theme),
                      const SizedBox(height: 24),
                      Text('Monthly Spending',
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 220,
                        child: _buildBarChart(theme),
                      ),
                      const SizedBox(height: 24),
                      Text('By Category',
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 200,
                        child: _buildPieChart(theme),
                      ),
                      const SizedBox(height: 24),
                      Text('Top Stores', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      _buildTopStores(theme),
                    ],
                  ),
                ),
    );
  }

  Widget _buildDateFilter(ThemeData theme) {
    const labels = {
      _DateRange.month: '1M',
      _DateRange.threeMonths: '3M',
      _DateRange.sixMonths: '6M',
      _DateRange.year: '1Y',
      _DateRange.all: 'All',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _DateRange.values.map((range) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              key: ValueKey('filter_${range.name}'),
              label: Text(labels[range]!),
              selected: _selectedRange == range,
              onSelected: (selected) {
                if (selected) setState(() => _selectedRange = range);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryCard(ThemeData theme) {
    final receipts = _filteredReceipts;
    final totalSpent =
        receipts.fold(0.0, (sum, r) => sum + r.calculatedTotal);
    final avgPerReceipt =
        receipts.isEmpty ? 0.0 : totalSpent / receipts.length;

    return Card(
      key: const ValueKey('summary_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: _SummaryItem(
                label: 'Total Spent',
                value: '\$${totalSpent.toStringAsFixed(2)}',
                icon: Icons.attach_money,
                color: theme.colorScheme.primary,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Receipts',
                value: '${receipts.length}',
                icon: Icons.receipt_long,
                color: theme.colorScheme.tertiary,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Avg/Receipt',
                value: '\$${avgPerReceipt.toStringAsFixed(2)}',
                icon: Icons.trending_up,
                color: theme.colorScheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart(ThemeData theme) {
    final receipts = _filteredReceipts;
    final monthlyTotals = <String, double>{};
    for (final r in receipts) {
      if (r.date == null) continue;
      final key =
          '${r.date!.year}-${r.date!.month.toString().padLeft(2, '0')}';
      monthlyTotals[key] = (monthlyTotals[key] ?? 0) + r.calculatedTotal;
    }

    if (monthlyTotals.isEmpty) {
      return const Center(child: Text('No data for selected period'));
    }

    final sortedKeys = monthlyTotals.keys.toList()..sort();
    final maxY = monthlyTotals.values.reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY * 1.2,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                '\$${rod.toY.toStringAsFixed(0)}',
                TextStyle(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= sortedKeys.length) {
                  return const SizedBox.shrink();
                }
                final parts = sortedKeys[idx].split('-');
                final monthNames = [
                  '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
                ];
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    monthNames[int.parse(parts[1])],
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 50,
              getTitlesWidget: (value, meta) {
                return Text(
                  '\$${value.toInt()}',
                  style: theme.textTheme.labelSmall,
                );
              },
            ),
          ),
          topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(sortedKeys.length, (i) {
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: monthlyTotals[sortedKeys[i]]!,
                color: theme.colorScheme.primary,
                width: sortedKeys.length > 6 ? 12 : 20,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildPieChart(ThemeData theme) {
    final receipts = _filteredReceipts;
    final categoryTotals = <ReceiptCategory, double>{};
    for (final r in receipts) {
      categoryTotals[r.category] =
          (categoryTotals[r.category] ?? 0) + r.calculatedTotal;
    }

    if (categoryTotals.isEmpty) {
      return const Center(child: Text('No data for selected period'));
    }

    final total =
        categoryTotals.values.fold(0.0, (sum, v) => sum + v);
    final colors = [
      theme.colorScheme.primary,
      theme.colorScheme.secondary,
      theme.colorScheme.tertiary,
      theme.colorScheme.error,
      Colors.orange,
      Colors.teal,
      Colors.purple,
    ];

    final entries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Row(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sections: List.generate(entries.length, (i) {
                final entry = entries[i];
                final pct = (entry.value / total * 100);
                return PieChartSectionData(
                  value: entry.value,
                  title: '${pct.toStringAsFixed(0)}%',
                  color: colors[i % colors.length],
                  radius: 60,
                  titleStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }),
              sectionsSpace: 2,
              centerSpaceRadius: 30,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(entries.length, (i) {
            final entry = entries[i];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: colors[i % colors.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${entry.key.name[0].toUpperCase()}${entry.key.name.substring(1)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildTopStores(ThemeData theme) {
    final receipts = _filteredReceipts;
    final storeTotals = <String, double>{};
    for (final r in receipts) {
      if (r.storeName.isEmpty) continue;
      storeTotals[r.storeName] =
          (storeTotals[r.storeName] ?? 0) + r.calculatedTotal;
    }

    final sorted = storeTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top5 = sorted.take(5).toList();

    if (top5.isEmpty) {
      return const Text('No store data available');
    }

    return Column(
      children: top5.map((entry) {
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              entry.key[0].toUpperCase(),
              style: TextStyle(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          title: Text(entry.key, style: theme.textTheme.bodyMedium),
          trailing: Text(
            '\$${entry.value.toStringAsFixed(2)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 80,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No receipts yet',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Scan receipts to see spending insights',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
