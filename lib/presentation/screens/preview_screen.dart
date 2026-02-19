import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/screens/page_reorder_screen.dart';

class PreviewScreen extends ConsumerStatefulWidget {
  final List<String> imagePaths;

  const PreviewScreen({super.key, required this.imagePaths});

  @override
  ConsumerState<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends ConsumerState<PreviewScreen> {
  late final PageController _pageController;
  late List<String> _imagePaths;
  int _currentPage = 0;
  bool _isProcessing = false;
  int _processingPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _imagePaths = List.from(widget.imagePaths);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _deletePage(int index) {
    if (_imagePaths.length <= 1) {
      // Last page — confirm and go back
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove last page?'),
          content: const Text('This will discard all scanned pages.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      ).then((confirmed) {
        if (confirmed == true && mounted) {
          context.pop();
        }
      });
      return;
    }

    setState(() {
      _imagePaths.removeAt(index);
      if (_currentPage >= _imagePaths.length) {
        _currentPage = _imagePaths.length - 1;
      }
      // Jump to the adjusted page
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_currentPage);
        }
      });
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final item = _imagePaths.removeAt(oldIndex);
      _imagePaths.insert(newIndex, item);
      _currentPage = newIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_currentPage);
        }
      });
    });
  }

  Future<void> _processAndSave() async {
    setState(() {
      _isProcessing = true;
      _processingPage = 0;
    });

    try {
      final ocrService = ref.read(ocrServiceProvider);
      final results = <ScanResult>[];

      for (int i = 0; i < _imagePaths.length; i++) {
        if (mounted) {
          setState(() => _processingPage = i + 1);
        }
        final result = await ocrService.processImage(_imagePaths[i]);
        results.add(result);
      }

      if (mounted) {
        context.go('/results', extra: results);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR processing failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _openReorderScreen() async {
    if (_imagePaths.length < 2) return;

    final pages = _imagePaths
        .asMap()
        .entries
        .map((e) => ReorderPageItem(
              id: '${e.key}_${e.value}',
              imagePath: e.value,
              isEncrypted: false,
            ))
        .toList();

    final result = await Navigator.push<List<ReorderPageItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => PageReorderScreen(pages: pages),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _imagePaths = result.map((p) => p.imagePath).toList();
      _currentPage = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      });
    });
  }

  Future<void> _cropCurrentImage() async {
    final editService = ref.read(imageEditServiceProvider);
    final currentPath = _imagePaths[_currentPage];
    final croppedPath = await editService.cropAndRotate(currentPath);

    if (croppedPath != null && mounted) {
      setState(() {
        _imagePaths[_currentPage] = croppedPath;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        title: Text(
          _imagePaths.length == 1
              ? 'Scanned Document'
              : 'Page ${_currentPage + 1} of ${_imagePaths.length}',
        ),
        actions: [
          if (_imagePaths.length > 1)
            IconButton(
              key: const ValueKey('reorder_pages_button'),
              icon: const Icon(Icons.swap_vert),
              tooltip: 'Reorder pages',
              onPressed: _isProcessing ? null : _openReorderScreen,
            ),
          if (_imagePaths.length > 1)
            IconButton(
              key: const ValueKey('delete_page_button'),
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove page',
              onPressed: _isProcessing ? null : () => _deletePage(_currentPage),
            ),
          IconButton(
            key: const ValueKey('crop_button'),
            icon: const Icon(Icons.crop_rotate),
            tooltip: 'Crop & Rotate',
            onPressed: _isProcessing ? null : _cropCurrentImage,
          ),
          FilledButton.icon(
            onPressed: _isProcessing ? null : _processAndSave,
            icon: _isProcessing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check, size: 18),
            label: Text(_isProcessing ? 'Processing...' : 'Save'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Image preview
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _imagePaths.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    return InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 4.0,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Image.file(
                          File(_imagePaths[index]),
                          fit: BoxFit.contain,
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Page indicators for multi-page scans
              if (_imagePaths.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _imagePaths.length,
                      (index) => Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index == _currentPage
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                ),

              // Reorderable thumbnail strip for multi-page
              if (_imagePaths.length > 1)
                SizedBox(
                  height: 80,
                  child: ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _imagePaths.length,
                    onReorder: _onReorder,
                    proxyDecorator: (child, index, animation) {
                      return Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(8),
                        child: child,
                      );
                    },
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        key: ValueKey('thumb_${index}_${_imagePaths[index]}'),
                        onTap: () {
                          _pageController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: Container(
                          width: 60,
                          margin:
                              const EdgeInsets.only(right: 8, bottom: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: index == _currentPage
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant,
                              width: index == _currentPage ? 2 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Image.file(
                              File(_imagePaths[index]),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),

          // Processing progress overlay
          if (_isProcessing && _imagePaths.length > 1)
            Container(
              color: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.54),
              child: Center(
                child: Card(
                  margin: const EdgeInsets.all(32),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Processing page $_processingPage of ${_imagePaths.length}',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(
                          value: _processingPage / _imagePaths.length,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${(_processingPage / _imagePaths.length * 100).round()}%',
                          style: theme.textTheme.bodySmall,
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
