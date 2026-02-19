import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/vault_auth_screen.dart';

class FoldersScreen extends ConsumerWidget {
  const FoldersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foldersAsync = ref.watch(allFoldersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Folders'),
      ),
      body: foldersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error: $error')),
        data: (folders) {
          if (folders.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_outlined,
                      size: 80, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No folders', style: theme.textTheme.titleLarge),
                ],
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.3,
            ),
            itemCount: folders.length,
            itemBuilder: (context, index) {
              final folder = folders[index];
              return _FolderCard(
                folder: folder,
                onTap: () => folder.isVault
                    ? _openVaultFolder(context, ref, folder)
                    : context.push('/folder/${folder.id}'),
                onLongPress: folder.isVault
                    ? () => _showVaultOptions(context, ref, folder)
                    : folder.isDefault
                        ? null
                        : () => _showFolderOptions(context, ref, folder),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('add_folder_fab'),
        onPressed: () => _showCreateFolderDialog(context, ref),
        child: const Icon(Icons.create_new_folder),
      ),
    );
  }

  Future<void> _openVaultFolder(
      BuildContext context, WidgetRef ref, Folder folder) async {
    final vault = ref.read(vaultServiceProvider);

    // Check if PIN is set up
    final hasPin = await vault.hasPin();
    if (!hasPin) {
      // First time: set up PIN
      if (!context.mounted) return;
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const VaultAuthScreen(mode: VaultAuthMode.setup),
        ),
      );
      if (result == true && context.mounted) {
        context.push('/folder/${folder.id}');
      }
      return;
    }

    // Already unlocked this session
    if (vault.isUnlocked) {
      if (!context.mounted) return;
      context.push('/folder/${folder.id}');
      return;
    }

    // Need to authenticate
    if (!context.mounted) return;
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const VaultAuthScreen(mode: VaultAuthMode.verify),
      ),
    );
    if (result == true && context.mounted) {
      context.push('/folder/${folder.id}');
    }
  }

  Future<void> _showVaultOptions(
      BuildContext context, WidgetRef ref, Folder folder) async {
    final vault = ref.read(vaultServiceProvider);
    final hasPin = await vault.hasPin();
    if (!hasPin || !context.mounted) return;

    // Must be unlocked to change PIN
    if (!vault.isUnlocked) {
      if (!context.mounted) return;
      final authed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const VaultAuthScreen(mode: VaultAuthMode.verify),
        ),
      );
      if (authed != true || !context.mounted) return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.lock_reset),
              title: const Text('Change PIN'),
              onTap: () => Navigator.pop(context, 'change_pin'),
            ),
          ],
        ),
      ),
    );

    if (action == 'change_pin' && context.mounted) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              const VaultAuthScreen(mode: VaultAuthMode.changePin),
        ),
      );
    }
  }

  Future<void> _showCreateFolderDialog(
      BuildContext context, WidgetRef ref) async {
    final result = await showDialog<_FolderDialogResult>(
      context: context,
      builder: (context) => const _FolderDialog(),
    );
    if (result == null) return;

    final repo = await ref.read(folderRepositoryProvider.future);
    await repo.createFolder(
      result.name,
      iconCodePoint: result.iconCodePoint,
      colorValue: result.colorValue,
    );
  }

  Future<void> _showFolderOptions(
      BuildContext context, WidgetRef ref, Folder folder) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit Folder'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Theme.of(context).colorScheme.error),
              title: Text('Delete Folder', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (action == null || !context.mounted) return;

    if (action == 'edit') {
      final result = await showDialog<_FolderDialogResult>(
        context: context,
        builder: (context) => _FolderDialog(
          initialName: folder.name,
          initialIcon: folder.iconCodePoint,
          initialColor: folder.colorValue,
        ),
      );
      if (result == null) return;
      final repo = await ref.read(folderRepositoryProvider.future);
      await repo.updateFolder(
        folder.id,
        name: result.name,
        iconCodePoint: result.iconCodePoint,
        colorValue: result.colorValue,
      );
    } else if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete Folder'),
          content: Text(
            'Delete "${folder.name}"? Scans will be moved out of this folder but not deleted.',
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
      if (confirmed == true) {
        final repo = await ref.read(folderRepositoryProvider.future);
        await repo.deleteFolder(folder.id);
      }
    }
  }
}

class _FolderCard extends StatelessWidget {
  final Folder folder;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FolderCard({
    required this.folder,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Icon(
                    folder.icon,
                    size: 36,
                    color: folder.color,
                  ),
                  if (folder.isVault)
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.shield,
                        size: 14,
                        color: folder.color,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                folder.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                folder.isVault
                    ? '${folder.scanCount} secured'
                    : '${folder.scanCount} item${folder.scanCount == 1 ? '' : 's'}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FolderDialogResult {
  final String name;
  final int iconCodePoint;
  final int colorValue;

  _FolderDialogResult({
    required this.name,
    required this.iconCodePoint,
    required this.colorValue,
  });
}

class _FolderDialog extends StatefulWidget {
  final String? initialName;
  final int? initialIcon;
  final int? initialColor;

  const _FolderDialog({
    this.initialName,
    this.initialIcon,
    this.initialColor,
  });

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late TextEditingController _nameController;
  late int _selectedIcon;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _selectedIcon = widget.initialIcon ?? Icons.folder.codePoint;
    _selectedColor = widget.initialColor ?? 0xFF6750A4;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialName != null;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Folder' : 'New Folder'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const ValueKey('folder_name_field'),
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Folder name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Text('Icon', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Folder.availableIcons.map((icon) {
                final isSelected = icon.codePoint == _selectedIcon;
                return InkWell(
                  onTap: () =>
                      setState(() => _selectedIcon = icon.codePoint),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: isSelected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.primary,
                              width: 2,
                            )
                          : null,
                      color: isSelected
                          ? Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.1)
                          : null,
                    ),
                    child: Icon(icon, size: 24),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text('Color', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Folder.availableColors.map((color) {
                final isSelected = color.toARGB32() == _selectedColor;
                return InkWell(
                  onTap: () =>
                      setState(() => _selectedColor = color.toARGB32()),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: isSelected
                          ? Border.all(color: Colors.white, width: 3)
                          : null,
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.5),
                                blurRadius: 8,
                              )
                            ]
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 20)
                        : null,
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              _FolderDialogResult(
                name: name,
                iconCodePoint: _selectedIcon,
                colorValue: _selectedColor,
              ),
            );
          },
          child: Text(isEditing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
