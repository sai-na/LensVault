import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';
import 'package:lens_vault/presentation/screens/vault_auth_screen.dart';
import 'package:lens_vault/presentation/screens/search_screen.dart';
import 'package:lens_vault/presentation/widgets/folder_picker_sheet.dart';

final _folderScansProvider =
    FutureProvider.family<List<ScanResult>, int>((ref, folderId) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final encService = ref.read(imageEncryptionServiceProvider);
  final repo = ScanRepository(db, encryptionService: encService);
  return repo.getStandaloneScansByFolder(folderId);
});

final _folderDetailProvider =
    FutureProvider.family<Folder?, int>((ref, folderId) async {
  final repo = await ref.watch(folderRepositoryProvider.future);
  return repo.getFolderById(folderId);
});

class FolderDetailScreen extends ConsumerStatefulWidget {
  final int folderId;

  const FolderDetailScreen({super.key, required this.folderId});

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen> {
  final Set<int> _selectedProjectIds = {};
  bool _selectionMode = false;

  int get folderId => widget.folderId;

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

  Future<void> _deleteSelected() async {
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
    ref.invalidate(folderProjectsProvider(folderId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted $count project${count == 1 ? '' : 's'}')),
    );
    _exitSelectionMode();
  }

  Future<void> _moveSelected() async {
    final folder = await showFolderPickerSheet(
      context,
      ref,
      excludeFolderId: folderId,
    );
    if (folder == null || !mounted) return;

    final repo = await ref.read(projectRepositoryProvider.future);
    final count = _selectedProjectIds.length;
    await repo.moveProjectsToFolder(_selectedProjectIds.toList(), folder.id);
    if (!mounted) return;
    ref.invalidate(folderProjectsProvider(folderId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Moved $count project${count == 1 ? '' : 's'} to ${folder.name}')),
    );
    _exitSelectionMode();
  }

  @override
  Widget build(BuildContext context) {
    final folderAsync = ref.watch(_folderDetailProvider(folderId));
    final projectsAsync = ref.watch(folderProjectsProvider(folderId));
    final scansAsync = ref.watch(_folderScansProvider(folderId));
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
                    onPressed: _selectedProjectIds.isNotEmpty ? _moveSelected : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    tooltip: 'Delete',
                    onPressed: _selectedProjectIds.isNotEmpty ? _deleteSelected : null,
                  ),
                ],
              )
            : AppBar(
                title: folderAsync.when(
                  loading: () => const Text('Folder'),
                  error: (_, __) => const Text('Folder'),
                  data: (folder) => Text(folder?.name ?? 'Folder'),
                ),
                actions: [
                  if (folderAsync.valueOrNull?.isVault == true)
                    PopupMenuButton<String>(
                      onSelected: (value) async {
                        switch (value) {
                          case 'search':
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SearchScreen(folderId: widget.folderId),
                              ),
                            );
                          case 'biometric':
                            final vault = ref.read(vaultServiceProvider);
                            final enabled = await vault.isBiometricEnabled();
                            await vault.setBiometricEnabled(!enabled);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  !enabled
                                      ? 'Biometric unlock enabled'
                                      : 'Biometric unlock disabled',
                                ),
                              ),
                            );
                          case 'change_pin':
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const VaultAuthScreen(
                                  mode: VaultAuthMode.changePin,
                                ),
                              ),
                            );
                          case 'lock':
                            final vault = ref.read(vaultServiceProvider);
                            vault.lock();
                            ref.read(vaultStateProvider.notifier).state = false;
                            if (context.mounted) context.pop();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'search',
                          child: Row(
                            children: [
                              Icon(Icons.search, size: 20),
                              SizedBox(width: 12),
                              Text('Search Vault'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'biometric',
                          child: Row(
                            children: [
                              Icon(Icons.fingerprint, size: 20),
                              SizedBox(width: 12),
                              Text('Toggle Biometric'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'change_pin',
                          child: Row(
                            children: [
                              Icon(Icons.lock_reset, size: 20),
                              SizedBox(width: 12),
                              Text('Change PIN'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'lock',
                          child: Row(
                            children: [
                              Icon(Icons.lock_outline, size: 20),
                              SizedBox(width: 12),
                              Text('Lock Vault'),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
        body: _buildBody(context, ref, projectsAsync, scansAsync, theme),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<Project>> projectsAsync,
    AsyncValue<List<ScanResult>> scansAsync,
    ThemeData theme,
  ) {
    if (projectsAsync is AsyncLoading || scansAsync is AsyncLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (projectsAsync is AsyncError) {
      return Center(child: Text('Error: ${projectsAsync.error}'));
    }
    if (scansAsync is AsyncError) {
      return Center(child: Text('Error: ${scansAsync.error}'));
    }

    final projects = projectsAsync.valueOrNull ?? [];
    final scans = scansAsync.valueOrNull ?? [];

    if (projects.isEmpty && scans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open,
                size: 80, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text('Nothing in this folder',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Move projects or scans here',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        ...projects.map((project) => _ProjectTile(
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
            )),
        if (projects.isNotEmpty && scans.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text('Standalone Scans',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                )),
          ),
        ...scans.map((scan) => _ScanTile(
              scan: scan,
              onTap: () => context.push('/results', extra: [scan]),
              onLongPress: () =>
                  _showScanOptions(context, ref, scan, folderId),
            )),
      ],
    );
  }

  Future<void> _showScanOptions(
    BuildContext context,
    WidgetRef ref,
    ScanResult scan,
    int currentFolderId,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.drive_file_move),
              title: const Text('Move to Another Folder'),
              onTap: () => Navigator.pop(context, 'move'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_off),
              title: const Text('Remove from Folder'),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );

    if (action == null || !context.mounted) return;

    final folderRepo = await ref.read(folderRepositoryProvider.future);
    final scanId = int.parse(scan.id);

    if (action == 'move') {
      if (!context.mounted) return;
      final folder = await showFolderPickerSheet(
        context,
        ref,
        excludeFolderId: currentFolderId,
      );
      if (folder == null) return;
      await folderRepo.moveScanToFolder(scanId, folder.id);
      if (!context.mounted) return;
      ref.invalidate(_folderScansProvider(currentFolderId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved to ${folder.name}')),
      );
    } else if (action == 'remove') {
      await folderRepo.moveScanToFolder(scanId, null);
      if (!context.mounted) return;
      ref.invalidate(_folderScansProvider(currentFolderId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removed from folder')),
      );
    }
  }
}

class _ProjectTile extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool selectionMode;

  const _ProjectTile({
    required this.project,
    required this.onTap,
    this.onLongPress,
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
                        child: Icon(Icons.folder,
                            size: 24, color: theme.colorScheme.onSurfaceVariant),
                      ),
              ),
            ),
      title: Text(
        project.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${project.scanCount} page${project.scanCount == 1 ? '' : 's'}',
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

class _ScanTile extends StatelessWidget {
  final ScanResult scan;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ScanTile({required this.scan, required this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = File(scan.imagePath).existsSync();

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
      ),
      subtitle: Text(
        '${scan.wordCount} words · ${scan.scanType.name}',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
