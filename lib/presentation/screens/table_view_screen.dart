import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/detected_table.dart';
import 'package:lens_vault/services/export_service.dart';

class TableViewScreen extends ConsumerStatefulWidget {
  final DetectedTable table;

  const TableViewScreen({super.key, required this.table});

  @override
  ConsumerState<TableViewScreen> createState() => _TableViewScreenState();
}

class _TableViewScreenState extends ConsumerState<TableViewScreen> {
  late List<TextEditingController> _headerControllers;
  late List<List<TextEditingController>> _rowControllers;
  bool _firstRowAsHeader = true;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    _headerControllers = widget.table.headers
        .map((h) => TextEditingController(text: h))
        .toList();
    _rowControllers = widget.table.rows
        .map((row) =>
            row.map((cell) => TextEditingController(text: cell)).toList())
        .toList();
  }

  @override
  void dispose() {
    for (final c in _headerControllers) {
      c.dispose();
    }
    for (final row in _rowControllers) {
      for (final c in row) {
        c.dispose();
      }
    }
    super.dispose();
  }

  DetectedTable _getCurrentTable() {
    final headers = _headerControllers.map((c) => c.text).toList();
    final rows =
        _rowControllers.map((row) => row.map((c) => c.text).toList()).toList();
    return DetectedTable(headers: headers, rows: rows);
  }

  Future<void> _exportCsv() async {
    final table = _getCurrentTable();
    final exportService = ExportService();
    final path = await exportService.exportCsvToDownloads(table);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to Downloads: ${path.split('/').last}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final columnCount = widget.table.columnCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.table.rowCount + 1} rows x $columnCount cols',
        ),
        actions: [
          IconButton(
            key: const ValueKey('export_csv_button'),
            icon: const Icon(Icons.file_download),
            tooltip: 'Export CSV',
            onPressed: _exportCsv,
          ),
        ],
      ),
      body: Column(
        children: [
          // First row as header toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Checkbox(
                  value: _firstRowAsHeader,
                  onChanged: (v) =>
                      setState(() => _firstRowAsHeader = v ?? true),
                ),
                Text(
                  'First row as header',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),

          // Table content
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Table(
                    border: TableBorder.all(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    children: [
                      // Header row
                      TableRow(
                        decoration: BoxDecoration(
                          color: _firstRowAsHeader
                              ? theme.colorScheme.primaryContainer
                              : null,
                        ),
                        children: List.generate(
                          columnCount,
                          (col) => _TableCell(
                            controller: _headerControllers[col],
                            isHeader: _firstRowAsHeader,
                          ),
                        ),
                      ),
                      // Data rows
                      for (int r = 0; r < _rowControllers.length; r++)
                        TableRow(
                          decoration: BoxDecoration(
                            color: r.isEven
                                ? theme.colorScheme.surfaceContainerLowest
                                : null,
                          ),
                          children: List.generate(
                            columnCount,
                            (col) => _TableCell(
                              controller: col < _rowControllers[r].length
                                  ? _rowControllers[r][col]
                                  : TextEditingController(),
                              isHeader: false,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableCell extends StatelessWidget {
  final TextEditingController controller;
  final bool isHeader;

  const _TableCell({
    required this.controller,
    this.isHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 60, maxWidth: 200),
        child: TextField(
          controller: controller,
          style: isHeader
              ? theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.bold)
              : theme.textTheme.bodyMedium,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            border: InputBorder.none,
          ),
          maxLines: null,
        ),
      ),
    );
  }
}
