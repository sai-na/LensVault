import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';

class SearchScreen extends ConsumerStatefulWidget {
  final int? folderId;

  const SearchScreen({super.key, this.folderId});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<ScanResult> _results = [];
  bool _isSearching = false;
  bool _hasSearched = false;

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _results = [];
        _hasSearched = false;
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);

    final db = await ref.read(appDatabaseProvider.future);
    final repo = ScanRepository(db);
    final List<ScanResult> results;
    if (widget.folderId != null) {
      results = await repo.searchScans(q, onlyFolderId: widget.folderId);
    } else {
      final vaultId = await ref.read(vaultFolderIdProvider.future);
      results = await repo.searchScans(q, excludeFolderId: vaultId);
    }

    if (!mounted) return;
    setState(() {
      _results = results;
      _isSearching = false;
      _hasSearched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const ValueKey('search_field'),
          controller: _searchController,
          autofocus: true,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: widget.folderId != null ? 'Search vault...' : 'Search scans...',
            border: InputBorder.none,
          ),
          style: theme.textTheme.titleMedium,
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              key: const ValueKey('clear_search'),
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                _onSearchChanged('');
              },
            ),
        ],
      ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_hasSearched) {
      return _buildEmptyPrompt(theme);
    }

    if (_results.isEmpty) {
      return _buildNoResults(theme);
    }

    return _buildResults(theme);
  }

  Widget _buildEmptyPrompt(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search, size: 80, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            'Search your scans',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Find text across all your documents,\nreceipts, and business cards',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(ThemeData theme) {
    return Center(
      key: const ValueKey('no_results'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text('No results found', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Try different keywords',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults(ThemeData theme) {
    final query = _searchController.text.trim();
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final scan = _results[index];
        return _SearchResultTile(
          scan: scan,
          query: query,
          onTap: () {
            if (scan.projectId != null) {
              context.push('/project/${scan.projectId}');
            } else {
              context.push('/results', extra: [scan]);
            }
          },
        );
      },
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final ScanResult scan;
  final String query;
  final VoidCallback onTap;

  const _SearchResultTile({
    required this.scan,
    required this.query,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = File(scan.imagePath).existsSync();
    final snippet = _extractSnippet(scan.extractedText, query);

    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 48,
          height: 48,
          child: hasImage
              ? EncryptedImage(imagePath: scan.imagePath, fit: BoxFit.cover)
              : Container(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(Icons.image,
                      color: theme.colorScheme.onSurfaceVariant),
                ),
        ),
      ),
      title: Text(
        scan.hasText
            ? scan.extractedText.split('\n').first
            : 'Scan ${scan.id}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge,
      ),
      subtitle: snippet != null
          ? _HighlightedText(text: snippet, query: query)
          : Text(
              '${scan.wordCount} words · ${scan.scanType.name}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
      onTap: onTap,
    );
  }

  /// Extract a snippet around the first occurrence of the query.
  String? _extractSnippet(String text, String query) {
    if (query.isEmpty || text.isEmpty) return null;
    final lower = text.toLowerCase();
    final qLower = query.toLowerCase();
    final idx = lower.indexOf(qLower);
    if (idx == -1) return null;

    const contextChars = 40;
    final start = (idx - contextChars).clamp(0, text.length);
    final end = (idx + query.length + contextChars).clamp(0, text.length);

    final snippet = StringBuffer();
    if (start > 0) snippet.write('...');
    snippet.write(text.substring(start, end).replaceAll('\n', ' '));
    if (end < text.length) snippet.write('...');

    return snippet.toString();
  }
}

/// Renders text with highlighted query matches.
class _HighlightedText extends StatelessWidget {
  final String text;
  final String query;

  const _HighlightedText({required this.text, required this.query});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (query.isEmpty) {
      return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis);
    }

    final spans = <TextSpan>[];
    final lower = text.toLowerCase();
    final qLower = query.toLowerCase();
    var lastEnd = 0;

    while (true) {
      final idx = lower.indexOf(qLower, lastEnd);
      if (idx == -1) break;

      // Add text before match
      if (idx > lastEnd) {
        spans.add(TextSpan(
          text: text.substring(lastEnd, idx),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ));
      }

      // Add highlighted match
      spans.add(TextSpan(
        text: text.substring(idx, idx + query.length),
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
        ),
      ));

      lastEnd = idx + query.length;
    }

    // Add remaining text
    if (lastEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastEnd),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ));
    }

    return RichText(
      text: TextSpan(children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
