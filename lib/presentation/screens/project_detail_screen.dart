import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/screens/page_reorder_screen.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';
import 'package:lens_vault/services/export_service.dart';
import 'package:lens_vault/presentation/providers/settings_provider.dart';
import 'package:share_plus/share_plus.dart';

class ProjectDetailScreen extends ConsumerStatefulWidget {
  final int projectId;

  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  Project? _project;
  bool _isLoading = true;
  bool _isAddingPages = false;

  @override
  void initState() {
    super.initState();
    _loadProject();
  }

  Future<void> _loadProject() async {
    final repo = await ref.read(projectRepositoryProvider.future);
    final project = await repo.getProjectWithScans(widget.projectId);
    if (mounted) {
      setState(() {
        _project = project;
        _isLoading = false;
      });
    }
  }

  Future<void> _addMorePages() async {
    setState(() => _isAddingPages = true);

    try {
      final scannerService = ref.read(documentScannerServiceProvider);
      final paths = await scannerService.scanDocument();

      if (paths.isEmpty || !mounted) {
        if (mounted) setState(() => _isAddingPages = false);
        return;
      }

      final ocrService = ref.read(ocrServiceProvider);
      final scanRepo = await ref.read(scanRepositoryProvider.future);
      var nextOrder =
          await scanRepo.getNextPageOrder(widget.projectId);

      for (final path in paths) {
        final result = await ocrService.processImage(path);
        await scanRepo.saveScan(
          result,
          projectId: widget.projectId,
          pageOrder: nextOrder++,
        );
      }

      if (mounted) {
        triggerFeedback(ref, heavy: true);
        setState(() => _isAddingPages = false);
        await _loadProject();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Added ${paths.length} page${paths.length > 1 ? 's' : ''}'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAddingPages = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add pages: $e')),
        );
      }
    }
  }

  Future<void> _deleteScan(ScanResult scan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Page'),
        content:
            const Text('Delete this page? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final scanRepo = await ref.read(scanRepositoryProvider.future);
      await scanRepo.deleteScan(int.parse(scan.id));

      // If no pages remain, delete the project and go back
      final repo = await ref.read(projectRepositoryProvider.future);
      final updated = await repo.getProjectWithScans(widget.projectId);
      if (updated == null || updated.scanCount == 0) {
        final folderId = _project?.folderId;
        await repo.deleteProject(widget.projectId);
        if (folderId != null) {
          ref.invalidate(folderProjectsProvider(folderId));
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Last page deleted — project removed'),
            ),
          );
          context.pop();
        }
        return;
      }

      await _loadProject();
    }
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final project = _project;
    if (project == null) return;

    if (newIndex > oldIndex) newIndex--;
    final scans = List<ScanResult>.from(project.scans);
    final item = scans.removeAt(oldIndex);
    scans.insert(newIndex, item);

    // Update UI immediately
    setState(() {
      _project = Project(
        id: project.id,
        name: project.name,
        createdAt: project.createdAt,
        scans: scans,
      );
    });

    // Persist to database
    final scanRepo = await ref.read(scanRepositoryProvider.future);
    await scanRepo.reorderScans(
      widget.projectId,
      scans.map((s) => int.parse(s.id)).toList(),
    );
  }

  Future<void> _openReorderScreen() async {
    final project = _project;
    if (project == null || project.scans.length < 2) return;

    final pages = project.scans
        .map((s) => ReorderPageItem(
              id: s.id,
              imagePath: s.imagePath,
              isEncrypted: true,
            ))
        .toList();

    final result = await Navigator.push<List<ReorderPageItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => PageReorderScreen(pages: pages),
      ),
    );

    if (result == null || !mounted) return;

    // Update UI immediately
    final reorderedScans = <ScanResult>[];
    for (final page in result) {
      final scan = project.scans.firstWhere((s) => s.id == page.id);
      reorderedScans.add(scan);
    }
    setState(() {
      _project = Project(
        id: project.id,
        name: project.name,
        createdAt: project.createdAt,
        scans: reorderedScans,
      );
    });

    // Persist
    final scanRepo = await ref.read(scanRepositoryProvider.future);
    await scanRepo.reorderScans(
      widget.projectId,
      reorderedScans.map((s) => int.parse(s.id)).toList(),
    );
  }

  Future<void> _renameProject(Project project) async {
    final controller = TextEditingController(text: project.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Project'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Project name',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newName != null && newName.isNotEmpty && newName != project.name && mounted) {
      final repo = await ref.read(projectRepositoryProvider.future);
      await repo.renameProject(project.id, newName);
      _loadProject();
    }
  }

  Future<void> _deleteProject() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Delete "${_project?.name}" and all its scans? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final folderId = _project?.folderId;
      final repo = await ref.read(projectRepositoryProvider.future);
      await repo.deleteProject(widget.projectId);
      if (folderId != null) {
        ref.invalidate(folderProjectsProvider(folderId));
      }
      if (mounted) context.pop();
    }
  }

  void _showExportOptions() {
    final project = _project;
    if (project == null) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Export "${project.name}"',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('PDF - Images only'),
              onTap: () {
                Navigator.pop(context);
                _exportPdf(PdfExportMode.imagesOnly);
              },
            ),
            ListTile(
              leading: const Icon(Icons.text_snippet),
              title: const Text('PDF - Text only'),
              onTap: () {
                Navigator.pop(context);
                _exportPdf(PdfExportMode.textOnly);
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('PDF - Images + Text'),
              onTap: () {
                Navigator.pop(context);
                _exportPdf(PdfExportMode.both);
              },
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('Text file (.txt)'),
              onTap: () {
                Navigator.pop(context);
                _exportTxt();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf(PdfExportMode mode) async {
    final project = _project;
    if (project == null) return;

    _showLoadingSnackbar('Generating PDF...');

    try {
      final encService = ref.read(imageEncryptionServiceProvider);
      final exportService = ExportService(encryptionService: encService);
      final path = await exportService.exportAsPdf(project, mode);

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path)]),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _exportTxt() async {
    final project = _project;
    if (project == null) return;

    try {
      final exportService = ExportService();
      final path = await exportService.exportAsTxt(project);

      if (mounted) {
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path)]),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  void _showLoadingSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 16),
            Text(message),
          ],
        ),
        duration: const Duration(seconds: 30),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final project = _project;
    if (project == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Project not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _renameProject(project),
          child: Text(project.name),
        ),
        actions: [
          IconButton(
            key: const ValueKey('rename_button'),
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Rename',
            onPressed: () => _renameProject(project),
          ),
          if (project.scans.length > 1)
            IconButton(
              key: const ValueKey('reorder_button'),
              icon: const Icon(Icons.swap_vert),
              tooltip: 'Reorder pages',
              onPressed: _openReorderScreen,
            ),
          IconButton(
            key: const ValueKey('export_button'),
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: _showExportOptions,
          ),
          IconButton(
            key: const ValueKey('delete_project_button'),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete project',
            onPressed: _deleteProject,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('add_pages_fab'),
        onPressed: _isAddingPages ? null : _addMorePages,
        tooltip: 'Add more pages',
        child: _isAddingPages
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add_a_photo),
      ),
      body: project.scans.isEmpty
          ? Center(
              child: Text(
                'No scans in this project',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: project.scans.length,
              onReorder: (oldIndex, newIndex) =>
                  _onReorder(oldIndex, newIndex),
              proxyDecorator: (child, index, animation) {
                return Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: child,
                );
              },
              itemBuilder: (context, index) {
                final scan = project.scans[index];
                return _ScanListTile(
                  key: ValueKey('scan_${scan.id}'),
                  scan: scan,
                  pageNumber: index + 1,
                  onTap: () => context.push('/results', extra: [scan]),
                  onDelete: () => _deleteScan(scan),
                );
              },
            ),
    );
  }
}

class _ScanListTile extends StatelessWidget {
  final ScanResult scan;
  final int pageNumber;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ScanListTile({
    super.key,
    required this.scan,
    required this.pageNumber,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: 80,
              height: 80,
              child: EncryptedImage(
                imagePath: scan.imagePath,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Page $pageNumber',
                    style: theme.textTheme.titleSmall,
                  ),
                  if (scan.extractedText.isNotEmpty)
                    Text(
                      scan.extractedText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            // Drag handle
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.drag_handle),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onDelete,
              tooltip: 'Delete page',
            ),
          ],
        ),
      ),
    );
  }
}
