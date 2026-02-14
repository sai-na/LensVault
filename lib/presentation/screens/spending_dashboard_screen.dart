import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    extends ConsumerState<SpendingDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  _DateRange _selectedRange = _DateRange.threeMonths;
  Set<ReceiptCategory> _selectedCategories = {};
  String _searchQuery = '';
  String? _storeFilter;
  List<Receipt> _allReceipts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReceipts();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
    var receipts = _allReceipts;

    // Date filter
    if (_selectedRange != _DateRange.all) {
      final now = DateTime.now();
      final cutoff = switch (_selectedRange) {
        _DateRange.month => DateTime(now.year, now.month - 1, now.day),
        _DateRange.threeMonths => DateTime(now.year, now.month - 3, now.day),
        _DateRange.sixMonths => DateTime(now.year, now.month - 6, now.day),
        _DateRange.year => DateTime(now.year - 1, now.month, now.day),
        _DateRange.all => DateTime(2000),
      };
      receipts =
          receipts.where((r) => r.date != null && r.date!.isAfter(cutoff)).toList();
    }

    // Category filter
    if (_selectedCategories.isNotEmpty) {
      receipts = receipts
          .where((r) => _selectedCategories.contains(r.category))
          .toList();
    }

    // Store filter
    if (_storeFilter != null && _storeFilter!.isNotEmpty) {
      receipts =
          receipts.where((r) => r.storeName == _storeFilter).toList();
    }

    // Search filter
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      receipts = receipts.where((r) {
        if (r.storeName.toLowerCase().contains(q)) return true;
        return r.items.any((item) => item.name.toLowerCase().contains(q));
      }).toList();
    }

    return receipts;
  }

  String get _dominantCurrency {
    if (_allReceipts.isEmpty) return '\$';
    final counts = <String, int>{};
    for (final r in _allReceipts) {
      counts[r.currency] = (counts[r.currency] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spending Dashboard'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Receipts'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _allReceipts.isEmpty
              ? const _EmptyState(key: ValueKey('empty_state'))
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOverviewTab(theme),
                    _buildReceiptsTab(theme),
                  ],
                ),
    );
  }

  // ─── Overview Tab ───────────────────────────────────────────

  Widget _buildOverviewTab(ThemeData theme) {
    final currency = _dominantCurrency;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateFilter(theme),
          const SizedBox(height: 12),
          _buildCategoryFilter(theme),
          const SizedBox(height: 16),
          _buildSummaryCard(theme, currency),
          const SizedBox(height: 24),
          Text('Monthly Spending', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 220, child: _buildBarChart(theme, currency)),
          const SizedBox(height: 24),
          Text('By Category', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 200, child: _buildPieChart(theme)),
          const SizedBox(height: 24),
          Text('Top Stores', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          _buildTopStores(theme, currency),
        ],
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

  Widget _buildCategoryFilter(ThemeData theme) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: ReceiptCategory.values.map((cat) {
          final isSelected = _selectedCategories.contains(cat);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              key: ValueKey('cat_${cat.name}'),
              label: Text(
                cat.name[0].toUpperCase() + cat.name.substring(1),
              ),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedCategories = {..._selectedCategories, cat};
                  } else {
                    _selectedCategories = {..._selectedCategories}..remove(cat);
                  }
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryCard(ThemeData theme, String currency) {
    final receipts = _filteredReceipts;
    final totalSpent =
        receipts.fold(0.0, (sum, r) => sum + r.calculatedTotal);
    final avgPerReceipt =
        receipts.isEmpty ? 0.0 : totalSpent / receipts.length;
    final highest = receipts.isEmpty
        ? 0.0
        : receipts.map((r) => r.calculatedTotal).reduce((a, b) => a > b ? a : b);

    return Card(
      key: const ValueKey('summary_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: _SummaryItem(
                label: 'Total Spent',
                value: '$currency${totalSpent.toStringAsFixed(2)}',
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
                label: 'Avg',
                value: '$currency${avgPerReceipt.toStringAsFixed(2)}',
                icon: Icons.trending_up,
                color: theme.colorScheme.secondary,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Highest',
                value: '$currency${highest.toStringAsFixed(2)}',
                icon: Icons.arrow_upward,
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart(ThemeData theme, String currency) {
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
                '$currency${rod.toY.toStringAsFixed(0)}',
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
                const monthNames = [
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
                  '$currency${value.toInt()}',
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

    final total = categoryTotals.values.fold(0.0, (sum, v) => sum + v);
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
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  if (event is FlTapUpEvent &&
                      response?.touchedSection != null) {
                    final idx =
                        response!.touchedSection!.touchedSectionIndex;
                    if (idx >= 0 && idx < entries.length) {
                      setState(() {
                        _selectedCategories = {entries[idx].key};
                        _tabController.animateTo(1);
                      });
                    }
                  }
                },
              ),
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

  Widget _buildTopStores(ThemeData theme, String currency) {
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
            '$currency${entry.value.toStringAsFixed(2)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: () {
            setState(() {
              _storeFilter = entry.key;
              _tabController.animateTo(1);
            });
          },
        );
      }).toList(),
    );
  }

  // ─── Receipts Tab ───────────────────────────────────────────

  Widget _buildReceiptsTab(ThemeData theme) {
    final currency = _dominantCurrency;
    final receipts = _filteredReceipts;

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            key: const ValueKey('receipt_search'),
            decoration: InputDecoration(
              hintText: 'Search by store or item...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
            ),
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
        ),

        // Active filters
        if (_selectedCategories.isNotEmpty || _storeFilter != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (_storeFilter != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        label: Text(_storeFilter!),
                        onDeleted: () =>
                            setState(() => _storeFilter = null),
                      ),
                    ),
                  ..._selectedCategories.map((cat) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Chip(
                          label: Text(cat.name[0].toUpperCase() +
                              cat.name.substring(1)),
                          onDeleted: () => setState(() {
                            _selectedCategories = {..._selectedCategories}
                              ..remove(cat);
                          }),
                        ),
                      )),
                  if (_selectedCategories.isNotEmpty || _storeFilter != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _selectedCategories = {};
                        _storeFilter = null;
                      }),
                      child: const Text('Clear all'),
                    ),
                ],
              ),
            ),
          ),

        // Receipt list
        Expanded(
          child: receipts.isEmpty
              ? Center(
                  child: Text(
                    _searchQuery.isNotEmpty ||
                            _selectedCategories.isNotEmpty ||
                            _storeFilter != null
                        ? 'No receipts match your filters'
                        : 'No receipts yet',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: receipts.length,
                  itemBuilder: (context, index) {
                    final receipt = receipts[index];
                    return _buildReceiptTile(theme, receipt, currency);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildReceiptTile(
      ThemeData theme, Receipt receipt, String currency) {
    final categoryIcons = {
      ReceiptCategory.groceries: Icons.shopping_cart,
      ReceiptCategory.dining: Icons.restaurant,
      ReceiptCategory.gas: Icons.local_gas_station,
      ReceiptCategory.medical: Icons.medical_services,
      ReceiptCategory.office: Icons.business,
      ReceiptCategory.shopping: Icons.shopping_bag,
      ReceiptCategory.other: Icons.receipt,
    };

    return Dismissible(
      key: ValueKey('receipt_${receipt.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Receipt'),
            content:
                const Text('Are you sure you want to delete this receipt?'),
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
      },
      onDismissed: (_) async {
        if (receipt.id != null) {
          final repo = await ref.read(receiptRepositoryProvider.future);
          await repo.deleteReceipt(receipt.id!);
          _loadReceipts();
        }
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: theme.colorScheme.error,
        child: Icon(Icons.delete, color: theme.colorScheme.onError),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              categoryIcons[receipt.category] ?? Icons.receipt,
              color: theme.colorScheme.onPrimaryContainer,
              size: 20,
            ),
          ),
          title: Text(
            receipt.storeName.isNotEmpty ? receipt.storeName : 'Unknown Store',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            [
              if (receipt.date != null)
                '${receipt.date!.month}/${receipt.date!.day}/${receipt.date!.year}',
              '${receipt.items.length} items',
            ].join(' - '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: Text(
            '$currency${receipt.calculatedTotal.toStringAsFixed(2)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: () async {
            if (receipt.id != null) {
              await context.push('/receipt-detail/${receipt.id}');
              _loadReceipts();
            }
          },
        ),
      ),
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
          overflow: TextOverflow.ellipsis,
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
