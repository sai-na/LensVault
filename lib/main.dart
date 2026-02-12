import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/core/routes/app_router.dart';
import 'package:lens_vault/core/theme/app_theme.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: LensVaultApp()));
}

class LensVaultApp extends ConsumerStatefulWidget {
  const LensVaultApp({super.key});

  @override
  ConsumerState<LensVaultApp> createState() => _LensVaultAppState();
}

class _LensVaultAppState extends ConsumerState<LensVaultApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Lock vault when app goes to background
      ref.read(vaultServiceProvider).lock();
      ref.read(vaultStateProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'LensVault',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
    );
  }
}
