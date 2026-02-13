import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

class UsageLimitBanner extends ConsumerWidget {
  const UsageLimitBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = ref.watch(isPremiumProvider);
    if (isPremium) return const SizedBox.shrink();

    final remainingAsync = ref.watch(remainingScansProvider);

    return remainingAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (remaining) {
        final theme = Theme.of(context);
        final isLimitReached = remaining <= 0;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: isLimitReached
              ? theme.colorScheme.errorContainer
              : theme.colorScheme.primaryContainer,
          child: Row(
            children: [
              Icon(
                isLimitReached ? Icons.warning_amber : Icons.info_outline,
                size: 18,
                color: isLimitReached
                    ? theme.colorScheme.onErrorContainer
                    : theme.colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isLimitReached
                      ? 'Daily limit reached'
                      : '$remaining scan${remaining == 1 ? '' : 's'} remaining today',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isLimitReached
                        ? theme.colorScheme.onErrorContainer
                        : theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              if (isLimitReached)
                TextButton(
                  onPressed: () => context.push('/premium'),
                  child: Text(
                    'Upgrade',
                    style: TextStyle(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
