import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';

class PremiumGate extends ConsumerWidget {
  final Widget child;
  final String? featureName;

  const PremiumGate({
    super.key,
    required this.child,
    this.featureName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = ref.watch(isPremiumProvider);
    if (isPremium) return child;

    final theme = Theme.of(context);
    return Stack(
      children: [
        Opacity(opacity: 0.4, child: IgnorePointer(child: child)),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 32,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  featureName != null
                      ? 'Unlock $featureName'
                      : 'Premium Feature',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () => context.push('/premium'),
                  child: const Text('Upgrade'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows an upgrade dialog and returns true if user chose to navigate to premium.
Future<bool> showPremiumUpgradeDialog(
  BuildContext context, {
  String? featureName,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.workspace_premium),
      title: Text(featureName != null
          ? 'Unlock $featureName'
          : 'Premium Feature'),
      content: const Text(
        'This feature is available with a Premium subscription. Upgrade to unlock all features.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not Now'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Upgrade'),
        ),
      ],
    ),
  );

  if (result == true && context.mounted) {
    context.push('/premium');
  }
  return result ?? false;
}
