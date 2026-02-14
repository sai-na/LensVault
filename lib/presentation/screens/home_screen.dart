import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:lens_vault/presentation/widgets/usage_limit_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('LensVault'),
        actions: [
          IconButton(
            key: const ValueKey('search_button'),
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => context.push('/search'),
          ),
          IconButton(
            key: const ValueKey('history_button'),
            icon: const Icon(Icons.history),
            tooltip: 'Scan History',
            onPressed: () => context.push('/history'),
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
                case 'onboarding':
                  _replayOnboarding(context);
              }
            },
            itemBuilder: (context) => [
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
      body: Column(
        children: [
          const UsageLimitBanner(key: ValueKey('usage_limit_banner')),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.document_scanner_outlined,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome to LensVault',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap Scan to scan your first document',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _QuickAccessTile(
                          key: const ValueKey('tile_history'),
                          icon: Icons.history,
                          label: 'History',
                          onTap: () => context.push('/history'),
                        ),
                        const SizedBox(width: 16),
                        _QuickAccessTile(
                          key: const ValueKey('tile_folders'),
                          icon: Icons.folder_outlined,
                          label: 'Folders',
                          onTap: () => context.push('/folders'),
                        ),
                        const SizedBox(width: 16),
                        _QuickAccessTile(
                          key: const ValueKey('tile_spending'),
                          icon: Icons.bar_chart,
                          label: 'Spending',
                          onTap: () => context.push('/spending'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('scan_fab'),
        heroTag: 'doc_scan',
        onPressed: () => _startScan(context, ref),
        icon: const Icon(Icons.camera_alt),
        label: const Text('Scan'),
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
    final scanner = ref.read(documentScannerServiceProvider);
    final images = await scanner.scanDocument();

    if (images.isEmpty || !context.mounted) return;

    final barcodeService = ref.read(barcodeServiceProvider);
    final results = await barcodeService.scanImage(images.first);

    if (!context.mounted) return;

    if (results.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No barcode or QR code detected'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    context.push('/barcode-result', extra: results.first);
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
        width: 88,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.outlineVariant,
          ),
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
