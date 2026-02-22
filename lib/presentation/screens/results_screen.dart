import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/presentation/providers/settings_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/services/business_card_parser.dart';
import 'package:lens_vault/services/receipt_parser.dart';
import 'package:lens_vault/services/export_service.dart';
import 'package:lens_vault/services/table_detector.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';
import 'package:lens_vault/presentation/widgets/folder_picker_sheet.dart';
import 'package:lens_vault/presentation/widgets/premium_gate.dart';
import 'package:share_plus/share_plus.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  final List<ScanResult> results;

  const ResultsScreen({super.key, required this.results});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  bool _isSaved = false;
  late PageController _pageController;
  late ScrollController _thumbnailScrollController;
  late List<TextEditingController> _textControllers;
  int _currentTab = 0;
  bool _isSplitView = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _thumbnailScrollController = ScrollController();
    _textControllers = widget.results
        .map((r) => TextEditingController(text: r.extractedText))
        .toList();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbnailScrollController.dispose();
    for (final c in _textControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() => _currentTab = index);
    _scrollThumbnailToIndex(index);
  }

  void _scrollThumbnailToIndex(int index) {
    const itemWidth = 56.0; // 48 width + 8 margin
    final screenWidth = MediaQuery.of(context).size.width;
    final targetOffset =
        (index * itemWidth) - (screenWidth / 2) + (itemWidth / 2);
    final maxScroll = _thumbnailScrollController.position.maxScrollExtent;
    final clampedOffset = targetOffset.clamp(0.0, maxScroll);
    _thumbnailScrollController.animateTo(
      clampedOffset,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  void _jumpToPage(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _showPageGrid() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        maxChildSize: 0.8,
        minChildSize: 0.3,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text('Go to Page',
                      style: theme.textTheme.titleMedium),
                  const Spacer(),
                  Text('${widget.results.length} pages',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      )),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(12),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.75,
                ),
                itemCount: widget.results.length,
                itemBuilder: (context, i) {
                  final isActive = i == _currentTab;
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      _jumpToPage(i);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: isActive
                            ? Border.all(
                                color: theme.colorScheme.primary,
                                width: 2.5)
                            : Border.all(
                                color: theme.colorScheme.outlineVariant),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: EncryptedImage(
                              imagePath: widget.results[i].imagePath,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 2),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.surface
                                        .withValues(alpha: 0.85),
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(6),
                                  bottomRight: Radius.circular(6),
                                ),
                              ),
                              child: Text(
                                '${i + 1}',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isActive
                                      ? theme.colorScheme.onPrimary
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _combinedText =>
      _textControllers.map((c) => c.text).join('\n\n');

  bool get _looksLikeReceipt =>
      ReceiptParser.looksLikeReceipt(_textControllers[_currentTab].text);

  bool get _looksLikeBusinessCard =>
      BusinessCardParser.looksLikeBusinessCard(
          _textControllers[_currentTab].text);

  bool get _looksLikeTable {
    final result = widget.results[_currentTab];
    return TableDetector().looksLikeTable(result.textBlocks);
  }

  int get _totalWords {
    final text = _combinedText.trim();
    return text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
  }

  Future<void> _copyAllText() async {
    triggerFeedback(ref);
    await Clipboard.setData(ClipboardData(text: _combinedText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareText() async {
    if (_combinedText.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(text: _combinedText),
    );
  }

  Future<void> _shareWithImage() async {
    final currentResult = widget.results[_currentTab];
    final file = XFile(currentResult.imagePath);
    await SharePlus.instance.share(
      ShareParams(
        text: _textControllers[_currentTab].text,
        files: [file],
      ),
    );
  }

  Future<void> _exportAsPdf(PdfExportMode mode) async {
    final exportService = ref.read(exportServiceProvider);

    // Build ScanResults with potentially edited text
    final results = <ScanResult>[];
    for (var i = 0; i < widget.results.length; i++) {
      final r = widget.results[i];
      results.add(ScanResult(
        id: r.id,
        imagePath: r.imagePath,
        extractedText: _textControllers[i].text,
        textBlocks: r.textBlocks,
        createdAt: r.createdAt,
        scanType: r.scanType,
      ));
    }

    final pdfMargin = ref.read(pdfMarginProvider).toDouble();

    try {
      final path = await exportService.exportScanResultsAsPdf(
        results,
        mode: mode,
        margin: pdfMargin,
      );
      if (!mounted) return;

      final file = XFile(path);
      await SharePlus.instance.share(ShareParams(files: [file]));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }

  Future<void> _saveAsProject() async {
    // Check scan limit for free users
    final limiter = ref.read(usageLimiterProvider);
    final isPremium = ref.read(isPremiumProvider);
    final canScan = await limiter.canScan(isPremium: isPremium);
    if (!canScan) {
      if (!mounted) return;
      await showPremiumUpgradeDialog(context, featureName: 'Unlimited Scans');
      return;
    }
    if (!mounted) return;

    // Show dialog — controller is owned inside the dialog via StatefulBuilder
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final controller = TextEditingController(
          text:
              'Scan ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
        );
        return AlertDialog(
          title: const Text('Save Project'),
          content: TextField(
            key: const ValueKey('project_name_field'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Project name',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) =>
                Navigator.pop(dialogContext, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (name == null || name.isEmpty || !mounted) return;

    final projectRepo = await ref.read(projectRepositoryProvider.future);
    final scanRepo = await ref.read(scanRepositoryProvider.future);
    if (!mounted) return;

    final projectId = await projectRepo.createProject(name);

    // Auto-assign to "All Scans" folder
    final folderRepo = await ref.read(folderRepositoryProvider.future);
    final allScansFolder = await folderRepo.getAllScansFolder();
    if (allScansFolder != null) {
      await projectRepo.moveProjectToFolder(projectId, allScansFolder.id);
    }

    for (var i = 0; i < widget.results.length; i++) {
      final result = widget.results[i];
      final updatedResult = ScanResult(
        id: result.id,
        imagePath: result.imagePath,
        extractedText: _textControllers[i].text,
        textBlocks: result.textBlocks,
        createdAt: result.createdAt,
        scanType: result.scanType,
      );
      await scanRepo.saveScan(updatedResult, projectId: projectId, pageOrder: i);
    }

    if (!mounted) return;

    // Offer to move to a folder
    int? folderId = allScansFolder?.id;
    final folder = await showFolderPickerSheet(context, ref);
    if (folder != null) {
      final projectRepo2 = await ref.read(projectRepositoryProvider.future);
      await projectRepo2.moveProjectToFolder(projectId, folder.id);
      folderId = folder.id;
    }
    if (!mounted) return;

    // Track scan for free tier limit
    await limiter.incrementScan();

    // Show interstitial ad every N scans
    final adService = ref.read(adServiceProvider);
    await adService.incrementScanCount();

    triggerFeedback(ref, heavy: true);

    // Navigate to project view with folders in the back stack
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.go('/');
      context.push('/folders');
      if (folderId != null) {
        context.push('/folder/$folderId');
      }
      context.push('/project/$projectId');
    });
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
        title: hasMultiplePages
            ? GestureDetector(
                onTap: _showPageGrid,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'Page ${_currentTab + 1} of ${widget.results.length}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.grid_view,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant),
                  ],
                ),
              )
            : const Text('Scan Results'),
        actions: [
          IconButton(
            key: const ValueKey('save_button'),
            icon: Icon(_isSaved ? Icons.check : Icons.save),
            tooltip: _isSaved ? 'Saved' : 'Save to history',
            onPressed: _isSaved ? null : _saveAsProject,
          ),
          IconButton(
            key: const ValueKey('split_view_button'),
            icon: Icon(
                _isSplitView ? Icons.view_stream : Icons.vertical_split),
            tooltip: _isSplitView ? 'Scroll view' : 'Split view',
            onPressed: () => setState(() => _isSplitView = !_isSplitView),
          ),
          IconButton(
            key: const ValueKey('copy_button'),
            icon: const Icon(Icons.copy),
            tooltip: 'Copy all text',
            onPressed: _combinedText.isNotEmpty ? _copyAllText : null,
          ),
          PopupMenuButton<String>(
            key: const ValueKey('share_menu'),
            icon: const Icon(Icons.share),
            onSelected: (value) {
              switch (value) {
                case 'text':
                  _shareText();
                case 'image':
                  _shareWithImage();
                case 'pdf_searchable':
                  _exportAsPdf(PdfExportMode.searchable);
                case 'pdf_image':
                  _exportAsPdf(PdfExportMode.imagesOnly);
                case 'pdf_text':
                  _exportAsPdf(PdfExportMode.textOnly);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'pdf_searchable',
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf),
                  title: Text('Export searchable PDF'),
                  dense: true,
                ),
              ),
              const PopupMenuItem(
                value: 'pdf_image',
                child: ListTile(
                  leading: Icon(Icons.image),
                  title: Text('Export PDF (images only)'),
                  dense: true,
                ),
              ),
              const PopupMenuItem(
                value: 'pdf_text',
                child: ListTile(
                  leading: Icon(Icons.text_snippet),
                  title: Text('Export PDF (text only)'),
                  dense: true,
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'text',
                child: ListTile(
                  leading: Icon(Icons.content_copy),
                  title: Text('Share text'),
                  dense: true,
                ),
              ),
              const PopupMenuItem(
                value: 'image',
                child: ListTile(
                  leading: Icon(Icons.photo),
                  title: Text('Share with image'),
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
      body: hasMultiplePages
          ? PageView.builder(
              controller: _pageController,
              itemCount: widget.results.length,
              onPageChanged: _onPageChanged,
              physics: _isSplitView
                  ? const NeverScrollableScrollPhysics()
                  : null,
              itemBuilder: (context, i) => _ResultPageView(
                result: widget.results[i],
                textController: _textControllers[i],
                isSplitView: _isSplitView,
              ),
            )
          : _ResultPageView(
              result: widget.results.first,
              textController: _textControllers.first,
              isSplitView: _isSplitView,
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Thumbnail strip for multi-page
            if (hasMultiplePages)
              Container(
                height: 64,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListView.builder(
                  controller: _thumbnailScrollController,
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.results.length,
                  itemBuilder: (context, i) {
                    final isActive = i == _currentTab;
                    return GestureDetector(
                      onTap: () => _jumpToPage(i),
                      child: Container(
                        width: 48,
                        margin: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isActive
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            width: isActive ? 2.5 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: EncryptedImage(
                            imagePath: widget.results[i].imagePath,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (_looksLikeReceipt ||
                _looksLikeBusinessCard ||
                _looksLikeTable ||
                _combinedText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                  spacing: 8,
                  children: [
                    if (_looksLikeReceipt)
                      ActionChip(
                        key: const ValueKey('parse_receipt_chip'),
                        avatar: Icon(
                          ref.watch(isPremiumProvider)
                              ? Icons.receipt_long
                              : Icons.lock_outline,
                          size: 18,
                        ),
                        label: const Text('Parse as Receipt'),
                        onPressed: () {
                          if (!ref.read(isPremiumProvider)) {
                            showPremiumUpgradeDialog(context,
                                featureName: 'Receipt Intelligence');
                            return;
                          }
                          final result = widget.results[_currentTab];
                          final updated = ScanResult(
                            id: result.id,
                            imagePath: result.imagePath,
                            extractedText:
                                _textControllers[_currentTab].text,
                            textBlocks: result.textBlocks,
                            createdAt: result.createdAt,
                            scanType: ScanType.receipt,
                          );
                          context.push('/receipt', extra: updated);
                        },
                      ),
                    if (_looksLikeBusinessCard)
                      ActionChip(
                        key: const ValueKey('parse_card_chip'),
                        avatar: const Icon(Icons.contact_page, size: 18),
                        label: const Text('Parse as Business Card'),
                        onPressed: () {
                          final result = widget.results[_currentTab];
                          final updated = ScanResult(
                            id: result.id,
                            imagePath: result.imagePath,
                            extractedText:
                                _textControllers[_currentTab].text,
                            textBlocks: result.textBlocks,
                            createdAt: result.createdAt,
                            scanType: ScanType.card,
                          );
                          context.push('/business-card', extra: updated);
                        },
                      ),
                    if (_looksLikeTable)
                      ActionChip(
                        key: const ValueKey('parse_table_chip'),
                        avatar: const Icon(Icons.table_chart, size: 18),
                        label: const Text('Parse as Table'),
                        onPressed: () {
                          final result = widget.results[_currentTab];
                          final table = TableDetector()
                              .detectTable(result.textBlocks);
                          if (table != null) {
                            context.push('/table', extra: table);
                          }
                        },
                      ),
                    if (_combinedText.isNotEmpty)
                      ActionChip(
                        key: const ValueKey('translate_chip'),
                        avatar: Icon(
                          ref.watch(isPremiumProvider)
                              ? Icons.translate
                              : Icons.lock_outline,
                          size: 18,
                        ),
                        label: const Text('Translate'),
                        onPressed: () {
                          if (!ref.read(isPremiumProvider)) {
                            showPremiumUpgradeDialog(context,
                                featureName: 'Offline Translation');
                            return;
                          }
                          context.push(
                            '/translate',
                            extra: _textControllers[_currentTab].text,
                          );
                        },
                      ),
                  ],
                ),
                ),
              ),
            Text(
              '$_totalWords words extracted',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      ),
    );
  }
}

void _showFullScreenImage(BuildContext context, String imagePath) {
  final theme = Theme.of(context);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: theme.colorScheme.scrim,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          iconTheme: IconThemeData(color: theme.colorScheme.onInverseSurface),
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 5.0,
            child: EncryptedImage(
              imagePath: imagePath,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    ),
  );
}

class _ResultPageView extends StatelessWidget {
  final ScanResult result;
  final TextEditingController textController;
  final bool isSplitView;

  const _ResultPageView({
    required this.result,
    required this.textController,
    required this.isSplitView,
  });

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

    if (isSplitView) {
      return _buildSplitView(context, theme);
    }
    return _buildScrollView(context, theme);
  }

  Widget _buildSplitView(BuildContext context, ThemeData theme) {
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: EncryptedImage(
                  imagePath: result.imagePath,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: textController,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: theme.textTheme.bodyMedium,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(16),
                hintText: 'Edit extracted text...',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScrollView(BuildContext context, ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _showFullScreenImage(context, result.imagePath),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: EncryptedImage(
                  imagePath: result.imagePath,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Tap image to zoom',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Text(
                'Extracted Text',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              Text(
                'Tap to edit',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          TextField(
            controller: textController,
            maxLines: null,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ],
      ),
    );
  }
}
