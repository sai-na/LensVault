import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

class ResultsScreen extends StatefulWidget {
  final List<ScanResult> results;

  const ResultsScreen({super.key, required this.results});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.results.length,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _combinedText =>
      widget.results.map((r) => r.extractedText).join('\n\n');

  int get _totalWords =>
      widget.results.fold(0, (sum, r) => sum + r.wordCount);

  void _copyAllText() {
    Clipboard.setData(ClipboardData(text: _combinedText));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Text copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMultiplePages = widget.results.length > 1;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/'),
        ),
        title: const Text('Scan Results'),
        actions: [
          IconButton(
            key: const ValueKey('copy_button'),
            icon: const Icon(Icons.copy),
            tooltip: 'Copy all text',
            onPressed: _combinedText.isNotEmpty ? _copyAllText : null,
          ),
        ],
        bottom: hasMultiplePages
            ? TabBar(
                controller: _tabController,
                tabs: List.generate(
                  widget.results.length,
                  (i) => Tab(text: 'Page ${i + 1}'),
                ),
              )
            : null,
      ),
      body: hasMultiplePages
          ? TabBarView(
              controller: _tabController,
              children: widget.results
                  .map((r) => _ResultPageView(result: r))
                  .toList(),
            )
          : _ResultPageView(result: widget.results.first),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          '$_totalWords words extracted',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ResultPageView extends StatelessWidget {
  final ScanResult result;

  const _ResultPageView({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!result.hasText) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.text_snippet_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No text detected',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Try rescanning with better lighting or focus',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(result.imagePath),
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),

          // Extracted text
          Text(
            'Extracted Text',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            result.extractedText,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
