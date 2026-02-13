import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/widgets/encrypted_image.dart';
import 'package:lens_vault/presentation/widgets/folder_picker_sheet.dart';

final _folderScansProvider =
    FutureProvider.family<List<ScanResult>, int>((ref, folderId) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final repo = ScanRepository(db);
  return repo.getScansByFolder(folderId);
});

final _folderDetailProvider =
    FutureProvider.family<Folder?, int>((ref, folderId) async {
  final repo = await ref.watch(folderRepositoryProvider.future);
  return repo.getFolderById(folderId);
});

class FolderDetailScreen extends ConsumerWidget {
  final int folderId;

  const FolderDetailScreen({super.key, required this.folderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderAsync = ref.watch(_folderDetailProvider(folderId));
    final scansAsync = ref.watch(_folderScansProvider(folderId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: folderAsync.when(
          loading: () => const Text('Folder'),
          error: (_, __) => const Text('Folder'),
          data: (folder) => Text(folder?.name ?? 'Folder'),
        ),
      ),
      body: scansAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error: $error')),
        data: (scans) {
          if (scans.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open,
                      size: 80, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No scans in this folder',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Move scans here from the scan results',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: scans.length,
            itemBuilder: (context, index) {
              final scan = scans[index];
              return _ScanTile(
                scan: scan,
                onTap: () => context.push('/results', extra: [scan]),
                onLongPress: () =>
                    _showScanOptions(context, ref, scan, folderId),
              );
            },
          );
        },
      ),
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
