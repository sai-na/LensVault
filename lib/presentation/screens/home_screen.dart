import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/presentation/providers/scanner_provider.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:lens_vault/presentation/widgets/usage_limit_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LensVault'),
        actions: [
          IconButton(
            key: const ValueKey('spending_button'),
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Spending',
            onPressed: () => context.push('/spending'),
          ),
          IconButton(
            key: const ValueKey('folders_button'),
            icon: const Icon(Icons.folder),
            tooltip: 'Folders',
            onPressed: () => context.push('/folders'),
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
              if (value == 'onboarding') {
                _replayOnboarding(context);
              } else if (value == 'premium') {
                context.push('/premium');
              }
            },
            itemBuilder: (context) => [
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
            Icon(
              Icons.document_scanner_outlined,
              size: 80,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Welcome to LensVault',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Your private, offline document scanner',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
              ],
            ),
          ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            key: const ValueKey('handwriting_fab'),
            heroTag: 'handwriting',
            onPressed: () => context.push('/handwriting'),
            tooltip: 'Handwriting',
            child: const Icon(Icons.draw),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.small(
            key: const ValueKey('qr_generate_fab'),
            heroTag: 'qr_generate',
            onPressed: () => context.push('/qr-generator'),
            tooltip: 'Generate QR',
            child: const Icon(Icons.qr_code),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.small(
            key: const ValueKey('barcode_scan_fab'),
            heroTag: 'barcode_scan',
            onPressed: () => _startBarcodeScan(context, ref),
            tooltip: 'Scan QR/Barcode',
            child: const Icon(Icons.qr_code_scanner),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            key: const ValueKey('scan_fab'),
            heroTag: 'doc_scan',
            onPressed: () => _startScan(context, ref),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Scan'),
          ),
        ],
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

    if (images.isNotEmpty && context.mounted) {
      context.push('/preview', extra: images);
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
