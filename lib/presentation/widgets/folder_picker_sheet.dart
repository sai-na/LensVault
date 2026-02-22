import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/vault_auth_screen.dart';

/// Shows a bottom sheet to pick a folder. Returns the selected [Folder] or null.
/// Set [includeVault] to true to allow moving into the Vault (will require PIN).
Future<Folder?> showFolderPickerSheet(
  BuildContext context,
  WidgetRef ref, {
  bool includeVault = true,
  int? excludeFolderId,
}) {
  return showModalBottomSheet<Folder>(
    context: context,
    builder: (context) => _FolderPickerContent(
      includeVault: includeVault,
      excludeFolderId: excludeFolderId,
    ),
  );
}

class _FolderPickerContent extends ConsumerWidget {
  final bool includeVault;
  final int? excludeFolderId;

  const _FolderPickerContent({
    this.includeVault = true,
    this.excludeFolderId,
  });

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
              final pickable = folders.where((f) {
                if (f.id == excludeFolderId) return false;
                if (f.isVault && !includeVault) return false;
                return true;
              }).toList();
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
                    trailing: folder.isVault
                        ? const Icon(Icons.shield, size: 16)
                        : null,
                    subtitle: Text(
                      '${folder.scanCount} scan${folder.scanCount == 1 ? '' : 's'}',
                    ),
                    onTap: () async {
                      if (folder.isVault) {
                        // Require vault auth before moving into vault
                        final authed = await _authenticateVault(context, ref);
                        if (!authed || !context.mounted) return;
                      }
                      if (context.mounted) Navigator.pop(context, folder);
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Future<bool> _authenticateVault(BuildContext context, WidgetRef ref) async {
    final vault = ref.read(vaultServiceProvider);
    if (vault.isUnlocked) return true;

    final hasPin = await vault.hasPin();
    if (!hasPin) {
      if (!context.mounted) return false;
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const VaultAuthScreen(mode: VaultAuthMode.setup),
        ),
      );
      return result == true;
    }
    if (!context.mounted) return false;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const VaultAuthScreen(mode: VaultAuthMode.verify),
      ),
    );
    return result == true;
  }
}
