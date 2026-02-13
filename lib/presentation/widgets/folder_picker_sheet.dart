import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

/// Shows a bottom sheet to pick a folder. Returns the selected [Folder] or null.
Future<Folder?> showFolderPickerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<Folder>(
    context: context,
    builder: (context) => const _FolderPickerContent(),
  );
}

class _FolderPickerContent extends ConsumerWidget {
  const _FolderPickerContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foldersAsync = ref.watch(allFoldersProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Move to Folder',
              style: theme.textTheme.titleMedium,
            ),
          ),
          foldersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Error: $e'),
            ),
            data: (folders) {
              // Filter out vault folders
              final pickable =
                  folders.where((f) => !f.isVault).toList();
              if (pickable.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No folders available')),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: pickable.length,
                itemBuilder: (context, index) {
                  final folder = pickable[index];
                  return ListTile(
                    leading: Icon(folder.icon, color: folder.color),
                    title: Text(folder.name),
                    subtitle: Text(
                      '${folder.scanCount} scan${folder.scanCount == 1 ? '' : 's'}',
                    ),
                    onTap: () => Navigator.pop(context, folder),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
