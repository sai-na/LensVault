import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';

/// Represents a page that can be reordered.
class ReorderPageItem {
  final String id;
  final String imagePath;
  final bool isEncrypted;

  const ReorderPageItem({
    required this.id,
    required this.imagePath,
    this.isEncrypted = false,
  });
}

/// Office Lens-style page reorder screen.
/// Push with a list of [ReorderPageItem]s, returns the reordered list on Done.
class PageReorderScreen extends StatefulWidget {
  final List<ReorderPageItem> pages;

  const PageReorderScreen({super.key, required this.pages});

  @override
  State<PageReorderScreen> createState() => _PageReorderScreenState();
}

class _PageReorderScreenState extends State<PageReorderScreen> {
  late List<ReorderPageItem> _pages;

  @override
  void initState() {
    super.initState();
    _pages = List.from(widget.pages);
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final item = _pages.removeAt(oldIndex);
      _pages.insert(newIndex, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Reorder Pages (${_pages.length})'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, _pages),
            child: const Text('Done'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _pages.length < 2
          ? Center(
              child: Text(
                'Need at least 2 pages to reorder',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'Long press and drag to reorder',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _pages.length,
                    onReorder: _onReorder,
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, child) {
                          final scale = 1.0 + 0.02 * animation.value;
                          return Transform.scale(
                            scale: scale,
                            child: Material(
                              elevation: 8 * animation.value,
                              borderRadius: BorderRadius.circular(16),
                              shadowColor: theme.colorScheme.shadow
                                  .withValues(alpha: 0.3),
                              child: child,
                            ),
                          );
                        },
                        child: child,
                      );
                    },
                    itemBuilder: (context, index) {
                      final page = _pages[index];
                      return _PageCard(
                        key: ValueKey('reorder_${page.id}'),
                        page: page,
                        pageNumber: index + 1,
                        totalPages: _pages.length,
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _PageCard extends StatelessWidget {
  final ReorderPageItem page;
  final int pageNumber;
  final int totalPages;

  const _PageCard({
    super.key,
    required this.page,
    required this.pageNumber,
    required this.totalPages,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(
        height: 160,
        child: Row(
          children: [
            // Page thumbnail
            SizedBox(
              width: 120,
              height: 160,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  page.isEncrypted
                      ? EncryptedImage(
                          imagePath: page.imagePath,
                          fit: BoxFit.cover,
                        )
                      : Image.file(
                          File(page.imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                            child: Icon(
                              Icons.image,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                  // Page number badge
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: theme.colorScheme.shadow.withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          '$pageNumber',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Info section
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Page $pageNumber',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$pageNumber of $totalPages',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.drag_handle,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 28,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hold to\ndrag',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
