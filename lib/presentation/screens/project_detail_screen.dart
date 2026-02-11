import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/services/export_service.dart';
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final repo = await ref.read(projectRepositoryProvider.future);
      await repo.deleteProject(widget.projectId);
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

    final exportService = ExportService();
    final path = await exportService.exportAsPdf(project, mode);

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path)]),
      );
    }
  }

  Future<void> _exportTxt() async {
    final project = _project;
    if (project == null) return;

    final exportService = ExportService();
    final path = await exportService.exportAsTxt(project);

    if (mounted) {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path)]),
      );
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
        title: Text(project.name),
        actions: [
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
      body: project.scans.isEmpty
          ? Center(
              child: Text(
                'No scans in this project',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: project.scans.length,
              itemBuilder: (context, index) {
                final scan = project.scans[index];
                return _ScanThumbnailCard(
                  scan: scan,
                  pageNumber: index + 1,
                  onTap: () =>
                      context.push('/results', extra: [scan]),
                );
              },
            ),
    );
  }
}

class _ScanThumbnailCard extends StatelessWidget {
  final ScanResult scan;
  final int pageNumber;
  final VoidCallback onTap;

  const _ScanThumbnailCard({
    required this.scan,
    required this.pageNumber,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = File(scan.imagePath);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: file.existsSync()
                  ? Image.file(
                      file,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: Center(
                        child: Icon(
                          Icons.image_not_supported,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                'Page $pageNumber',
                style: theme.textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
