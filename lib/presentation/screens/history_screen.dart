import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';
import 'package:lens_vault/presentation/widgets/folder_picker_sheet.dart';
import 'package:lens_vault/presentation/widgets/premium_gate.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _isGridView = true;
  String? _selectedTag;
  bool _isBannerReady = false;
  final Set<int> _selectedProjectIds = {};
  bool _selectionMode = false;

  @override
  void initState() {
    super.initState();
    final adService = ref.read(adServiceProvider);
    adService.loadBannerAd(onLoaded: () {
      if (mounted) setState(() => _isBannerReady = true);
    });
    adService.loadInterstitialAd();
  }

  void _enterSelectionMode(int projectId) {
    setState(() {
      _selectionMode = true;
      _selectedProjectIds.add(projectId);
    });
  }

  void _toggleSelection(int projectId) {
    setState(() {
      if (_selectedProjectIds.contains(projectId)) {
        _selectedProjectIds.remove(projectId);
        if (_selectedProjectIds.isEmpty) _selectionMode = false;
      } else {
        _selectedProjectIds.add(projectId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedProjectIds.clear();
    });
  }

  void _selectAll(List<Project> projects) {
    setState(() {
      _selectedProjectIds.addAll(projects.map((p) => p.id));
    });
  }

  Future<void> _batchDelete() async {
    final count = _selectedProjectIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Projects'),
        content: Text(
          'Delete $count project${count == 1 ? '' : 's'} and all their scans? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final repo = await ref.read(projectRepositoryProvider.future);
    await repo.deleteProjects(_selectedProjectIds.toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted $count project${count == 1 ? '' : 's'}')),
    );
    _exitSelectionMode();
  }

  Future<void> _batchMove() async {
    final folder = await showFolderPickerSheet(context, ref);
    if (folder == null || !mounted) return;

    final repo = await ref.read(projectRepositoryProvider.future);
    final count = _selectedProjectIds.length;
    await repo.moveProjectsToFolder(_selectedProjectIds.toList(), folder.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Moved $count project${count == 1 ? '' : 's'} to ${folder.name}')),
    );
    _exitSelectionMode();
  }

  Future<void> _startScan() async {
    final scanner = ref.read(documentScannerServiceProvider);
    final images = await scanner.scanDocument();
    if (images.isNotEmpty && mounted) {
      context.push('/preview', extra: images);
    }
  }

  Future<void> _showProjectOptions(Project project) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.drive_file_move),
              title: const Text('Move to Folder'),
              onTap: () => Navigator.pop(context, 'move'),
            ),
            ListTile(
              leading: Icon(Icons.delete,
                  color: Theme.of(context).colorScheme.error),
              title: Text('Delete Project',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    if (action == 'move') {
      await _moveProjectToFolder(project);
    } else if (action == 'delete') {
      await _deleteProject(project);
    }
  }

  Future<void> _moveProjectToFolder(Project project) async {
    final folder = await showFolderPickerSheet(context, ref);
    if (folder == null || !mounted) return;

    final projectRepo = await ref.read(projectRepositoryProvider.future);
    await projectRepo.moveProjectToFolder(project.id, folder.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Moved "${project.name}" to ${folder.name}')),
    );
  }

  Future<void> _deleteProject(Project project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Delete "${project.name}" and all its ${project.scanCount} scan(s)? This cannot be undone.',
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

    if (confirmed == true) {
      final repo = await ref.read(projectRepositoryProvider.future);
      await repo.deleteProject(project.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projectsAsync = ref.watch(allProjectsProvider);
    final tagsAsync = ref.watch(allTagsProvider);
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelectionMode();
      },
      child: Scaffold(
      appBar: _selectionMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _exitSelectionMode,
              ),
              title: Text('${_selectedProjectIds.length} selected'),
              actions: [
                if (projectsAsync.valueOrNull != null)
                  IconButton(
                    icon: const Icon(Icons.select_all),
                    tooltip: 'Select all',
                    onPressed: () => _selectAll(projectsAsync.valueOrNull!),
                  ),
                IconButton(
                  icon: const Icon(Icons.drive_file_move),
                  tooltip: 'Move',
                  onPressed: _selectedProjectIds.isNotEmpty ? _batchMove : null,
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Delete',
                  onPressed: _selectedProjectIds.isNotEmpty ? _batchDelete : null,
                ),
              ],
            )
          : AppBar(
        title: const Text('Projects'),
        actions: [
          IconButton(
            key: const ValueKey('search_button'),
            icon: Icon(
              ref.watch(isPremiumProvider)
                  ? Icons.search
                  : Icons.search,
            ),
            tooltip: 'Search',
            onPressed: () {
              if (!ref.read(isPremiumProvider)) {
                showPremiumUpgradeDialog(context,
                    featureName: 'Full-Text Search');
                return;
              }
              context.push('/search');
            },
          ),
          IconButton(
            key: const ValueKey('folders_button'),
            icon: const Icon(Icons.folder),
            tooltip: 'Folders',
            onPressed: () => context.push('/folders'),
          ),
          IconButton(
            key: const ValueKey('view_toggle'),
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            tooltip: _isGridView ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
        ],
      ),
      body: Column(
        children: [
          // Tag filter chips
          tagsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (tags) {
              if (tags.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        key: const ValueKey('tag_all'),
                        label: const Text('All'),
                        selected: _selectedTag == null,
                        onSelected: (_) =>
                            setState(() => _selectedTag = null),
                      ),
                    ),
                    ...tags.map(
                      (tag) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(tag),
                          selected: _selectedTag == tag,
                          onSelected: (_) => setState(
                            () => _selectedTag =
                                _selectedTag == tag ? null : tag,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Projects list
          Expanded(
            child: projectsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text('Error loading projects: $error'),
              ),
              data: (projects) {
                if (projects.isEmpty) {
                  return _buildEmptyState(theme);
                }
                if (_isGridView) {
                  return _buildGridView(projects, theme);
                }
                return _buildListView(projects, theme);
              },
            ),
          ),
          // Banner ad
          if (_isBannerReady)
            Builder(builder: (context) {
              final ad = ref.read(adServiceProvider).bannerAd;
              if (ad == null) return const SizedBox.shrink();
              return SizedBox(
                width: ad.size.width.toDouble(),
                height: ad.size.height.toDouble(),
                child: AdWidget(ad: ad),
              );
            }),
        ],
      ),
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton(
              key: const ValueKey('scan_fab'),
              onPressed: _startScan,
              child: const Icon(Icons.camera_alt),
            ),
    ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_outlined,
            size: 80,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No projects yet',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Scan documents and save them as projects',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _startScan,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Start Scanning'),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(List<Project> projects, ThemeData theme) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: projects.length,
      itemBuilder: (context, index) {
        final project = projects[index];
        return _ProjectGridCard(
          project: project,
          selected: _selectedProjectIds.contains(project.id),
          selectionMode: _selectionMode,
          onTap: () {
            if (_selectionMode) {
              _toggleSelection(project.id);
            } else {
              context.push('/project/${project.id}');
            }
          },
          onLongPress: () {
            if (_selectionMode) {
              _toggleSelection(project.id);
            } else {
              _enterSelectionMode(project.id);
            }
          },
        );
      },
    );
  }

  Widget _buildListView(List<Project> projects, ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: projects.length,
      itemBuilder: (context, index) {
        final project = projects[index];
        return _ProjectListTile(
          project: project,
          selected: _selectedProjectIds.contains(project.id),
          selectionMode: _selectionMode,
          onTap: () {
            if (_selectionMode) {
              _toggleSelection(project.id);
            } else {
              context.push('/project/${project.id}');
            }
          },
          onLongPress: () {
            if (_selectionMode) {
              _toggleSelection(project.id);
            } else {
              _enterSelectionMode(project.id);
            }
          },
        );
      },
    );
  }
}

class _ProjectGridCard extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ProjectGridCard({
    required this.project,
    required this.onTap,
    required this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumbnailPath = project.firstImagePath;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  thumbnailPath != null
                      ? EncryptedImage(
                          imagePath: thumbnailPath,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Center(
                            child: Icon(
                              Icons.folder,
                              size: 48,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                  if (selectionMode)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Checkbox(
                        value: selected,
                        onChanged: (_) => onTap(),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${project.scanCount} page${project.scanCount == 1 ? '' : 's'} · ${_formatDate(project.createdAt)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

class _ProjectListTile extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ProjectListTile({
    required this.project,
    required this.onTap,
    required this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumbnailPath = project.firstImagePath;

    return ListTile(
      leading: selectionMode
          ? Checkbox(
              value: selected,
              onChanged: (_) => onTap(),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 48,
                height: 48,
                child: thumbnailPath != null
                    ? EncryptedImage(imagePath: thumbnailPath, fit: BoxFit.cover)
                    : Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.folder,
                          size: 24,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
      title: Text(
        project.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${project.scanCount} page${project.scanCount == 1 ? '' : 's'} · ${_formatDate(project.createdAt)}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

String _formatDate(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);

  if (diff.inDays == 0) {
    return 'Today';
  } else if (diff.inDays == 1) {
    return 'Yesterday';
  } else if (diff.inDays < 7) {
    return '${diff.inDays} days ago';
  } else {
    return '${date.day}/${date.month}/${date.year}';
  }
}
