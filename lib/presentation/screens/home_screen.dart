import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart' show GoRouter, GoRouterHelper;
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/providers/settings_provider.dart';
import 'package:lens_vault/services/barcode_service.dart';
import 'package:lens_vault/presentation/screens/live_barcode_scanner_screen.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:lens_vault/presentation/widgets/usage_limit_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (GoRouter.of(context).canPop()) {
          context.pop();
          return;
        }
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Exit LensVault?'),
            content: const Text('Are you sure you want to exit?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Exit'),
              ),
            ],
          ),
        );
        if (shouldExit == true && context.mounted) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('LensVault'),
        actions: [
          IconButton(
            key: const ValueKey('search_button'),
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => context.push('/search'),
          ),
PopupMenuButton<String>(
            key: const ValueKey('more_menu'),
            onSelected: (value) {
              switch (value) {
                case 'folders':
                  context.push('/folders');
                case 'spending':
                  context.push('/spending');
                case 'handwriting':
                  context.push('/handwriting');
                case 'qr_generator':
                  context.push('/qr-generator');
                case 'barcode_scan':
                  _startBarcodeScan(context, ref);
                case 'premium':
                  context.push('/premium');
                case 'settings':
                  context.push('/settings');
                case 'onboarding':
                  _replayOnboarding(context);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Settings'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'folders',
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Folders'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'spending',
                child: Row(
                  children: [
                    Icon(Icons.bar_chart, size: 20),
                    SizedBox(width: 12),
                    Text('Spending'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'handwriting',
                child: Row(
                  children: [
                    Icon(Icons.draw, size: 20),
                    SizedBox(width: 12),
                    Text('Handwriting'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'qr_generator',
                child: Row(
                  children: [
                    Icon(Icons.qr_code, size: 20),
                    SizedBox(width: 12),
                    Text('QR Generator'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'barcode_scan',
                child: Row(
                  children: [
                    Icon(Icons.qr_code_scanner, size: 20),
                    SizedBox(width: 12),
                    Text('QR / Barcode Scanner'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'premium',
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium, size: 20),
                    SizedBox(width: 12),
                    Text('Go Premium'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'onboarding',
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 20),
                    SizedBox(width: 12),
                    Text('App Tour'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const UsageLimitBanner(key: ValueKey('usage_limit_banner')),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Greeting
                  const SizedBox(height: 8),
                  Text(
                    'Welcome to LensVault',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your private, offline document scanner',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),

                  // Hero scan card
                  const SizedBox(height: 20),
                  _HeroScanCard(
                    key: const ValueKey('hero_scan'),
                    onTap: () => _startScan(context, ref),
                  ),

                  // Quick Actions
                  const SizedBox(height: 24),
                  Text(
                    'Quick Actions',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 2.4,
                    children: [
                      _ActionCard(
                        key: const ValueKey('action_qr_scan'),
                        icon: Icons.qr_code_scanner,
                        label: 'QR / Barcode',
                        onTap: () => _startBarcodeScan(context, ref),
                      ),
                      _ActionCard(
                        key: const ValueKey('action_handwriting'),
                        icon: Icons.draw,
                        label: 'Handwriting',
                        onTap: () => context.push('/handwriting'),
                      ),
                      _ActionCard(
                        key: const ValueKey('action_qr_gen'),
                        icon: Icons.qr_code,
                        label: 'QR Generator',
                        onTap: () => context.push('/qr-generator'),
                      ),
                      _ActionCard(
                        key: const ValueKey('action_translate'),
                        icon: Icons.translate,
                        label: 'Translate',
                        onTap: () => context.push('/translate'),
                      ),
                    ],
                  ),

                  // Quick Access
                  const SizedBox(height: 24),
                  Text(
                    'Quick Access',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _QuickAccessTile(
                          key: const ValueKey('tile_folders'),
                          icon: Icons.folder_outlined,
                          label: 'Folders',
                          onTap: () => context.push('/folders'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAccessTile(
                          key: const ValueKey('tile_spending'),
                          icon: Icons.bar_chart,
                          label: 'Spending',
                          onTap: () => context.push('/spending'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 16),
        child: FloatingActionButton.extended(
          key: const ValueKey('scan_fab'),
          heroTag: 'doc_scan',
          onPressed: () => _startScan(context, ref),
          icon: const Icon(Icons.camera_alt),
          label: const Text('Scan'),
        ),
      ),
    ),
    );
  }

  Future<void> _replayOnboarding(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(OnboardingScreen.onboardingCompleteKey, false);
    if (context.mounted) {
      context.go('/onboarding');
    }
  }

  Future<void> _startScan(BuildContext context, WidgetRef ref) async {
    final scanner = ref.read(documentScannerServiceProvider);
    final images = await scanner.scanDocument();

    if (images.isEmpty || !context.mounted) return;

    // Delay so audio system is ready after native scanner transition
    Future.delayed(const Duration(milliseconds: 200), () {
      triggerFeedback(ref);
    });

    final pageCount = images.length;
    final progress = ValueNotifier<int>(0);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ValueListenableBuilder<int>(
        valueListenable: progress,
        builder: (ctx, currentPage, _) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                pageCount == 1
                    ? 'Extracting text...'
                    : 'Processing page $currentPage of $pageCount',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: pageCount == 1 ? null : currentPage / pageCount,
              ),
              if (pageCount > 1) ...[
                const SizedBox(height: 8),
                Text(
                  '${(currentPage / pageCount * 100).round()}%',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    try {
      final ocrService = ref.read(ocrServiceProvider);
      final results = <ScanResult>[];

      for (int i = 0; i < images.length; i++) {
        progress.value = i + 1;
        final result = await ocrService.processImage(images[i]);
        results.add(result);
      }

      if (context.mounted) {
        Navigator.of(context).pop();
        context.go('/results', extra: results);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR processing failed: $e')),
        );
      }
    } finally {
      progress.dispose();
    }
  }

  Future<void> _startBarcodeScan(BuildContext context, WidgetRef ref) async {
    final result = await Navigator.push<BarcodeResult>(
      context,
      MaterialPageRoute(builder: (_) => const LiveBarcodeScannerScreen()),
    );
    if (result != null && context.mounted) {
      context.push('/barcode-result', extra: result);
    }
  }
}

class _HeroScanCard extends StatelessWidget {
  final VoidCallback onTap;

  const _HeroScanCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: theme.colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.camera_alt,
                  size: 28,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scan Document',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Point your camera at any document',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer
                            .withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 18,
                color: theme.colorScheme.onPrimaryContainer
                    .withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 24, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAccessTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
