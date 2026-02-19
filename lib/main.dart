import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/core/routes/app_router.dart';
import 'package:lens_vault/core/theme/app_theme.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/providers/settings_provider.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:lens_vault/services/ad_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await AdService.initialize();
  final prefs = await SharedPreferences.getInstance();
  final onboardingComplete =
      prefs.getBool(OnboardingScreen.onboardingCompleteKey) ?? false;
  runApp(ProviderScope(
    child: LensVaultApp(showOnboarding: !onboardingComplete),
  ));
}

class LensVaultApp extends ConsumerStatefulWidget {
  final bool showOnboarding;

  const LensVaultApp({super.key, this.showOnboarding = false});

  @override
  ConsumerState<LensVaultApp> createState() => _LensVaultAppState();
}

class _LensVaultAppState extends ConsumerState<LensVaultApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    await initializeSettings(ref);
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
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'LensVault',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: createRouter(
        initialLocation: widget.showOnboarding ? '/onboarding' : '/',
      ),
    );
  }
}
