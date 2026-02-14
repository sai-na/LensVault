import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/screens/barcode_result_screen.dart';
import 'package:lens_vault/presentation/screens/business_card_view_screen.dart';
import 'package:lens_vault/presentation/screens/camera_screen.dart';
import 'package:lens_vault/presentation/screens/folder_detail_screen.dart';
import 'package:lens_vault/presentation/screens/folders_screen.dart';
import 'package:lens_vault/presentation/screens/history_screen.dart';
import 'package:lens_vault/presentation/screens/home_screen.dart';
import 'package:lens_vault/presentation/screens/onboarding_screen.dart';
import 'package:lens_vault/presentation/screens/preview_screen.dart';
import 'package:lens_vault/presentation/screens/project_detail_screen.dart';
import 'package:lens_vault/presentation/screens/qr_generator_screen.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/presentation/screens/receipt_detail_screen.dart';
import 'package:lens_vault/presentation/screens/receipt_view_screen.dart';
import 'package:lens_vault/presentation/screens/results_screen.dart';
import 'package:lens_vault/presentation/screens/handwriting_screen.dart';
import 'package:lens_vault/presentation/screens/search_screen.dart';
import 'package:lens_vault/presentation/screens/vault_auth_screen.dart';
import 'package:lens_vault/presentation/screens/translate_screen.dart';
import 'package:lens_vault/domain/entities/detected_table.dart';
import 'package:lens_vault/presentation/screens/table_view_screen.dart';
import 'package:lens_vault/presentation/screens/premium_upgrade_screen.dart';
import 'package:lens_vault/presentation/screens/spending_dashboard_screen.dart';
import 'package:lens_vault/services/barcode_service.dart';

GoRouter createRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/camera',
        builder: (context, state) => const CameraScreen(),
      ),
      GoRoute(
        path: '/preview',
        builder: (context, state) {
          final imagePaths = state.extra as List<String>;
          return PreviewScreen(imagePaths: imagePaths);
        },
      ),
      GoRoute(
        path: '/project/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return ProjectDetailScreen(projectId: id);
        },
      ),
      GoRoute(
        path: '/results',
        builder: (context, state) {
          final results = state.extra as List<ScanResult>;
          return ResultsScreen(results: results);
        },
      ),
      GoRoute(
        path: '/receipt',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is Receipt) {
            return ReceiptViewScreen(existingReceipt: extra);
          }
          return ReceiptViewScreen(scanResult: extra as ScanResult);
        },
      ),
      GoRoute(
        path: '/receipt-detail/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return ReceiptDetailScreen(receiptId: id);
        },
      ),
      GoRoute(
        path: '/business-card',
        builder: (context, state) {
          final scanResult = state.extra as ScanResult;
          return BusinessCardViewScreen(scanResult: scanResult);
        },
      ),
      GoRoute(
        path: '/barcode-result',
        builder: (context, state) {
          final result = state.extra as BarcodeResult;
          return BarcodeResultScreen(result: result);
        },
      ),
      GoRoute(
        path: '/qr-generator',
        builder: (context, state) => const QrGeneratorScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/folders',
        builder: (context, state) => const FoldersScreen(),
      ),
      GoRoute(
        path: '/folder/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return FolderDetailScreen(folderId: id);
        },
      ),
      GoRoute(
        path: '/table',
        builder: (context, state) {
          final table = state.extra as DetectedTable;
          return TableViewScreen(table: table);
        },
      ),
      GoRoute(
        path: '/translate',
        builder: (context, state) {
          final initialText = state.extra as String?;
          return TranslateScreen(initialText: initialText);
        },
      ),
      GoRoute(
        path: '/handwriting',
        builder: (context, state) => const HandwritingScreen(),
      ),
      GoRoute(
        path: '/premium',
        builder: (context, state) => const PremiumUpgradeScreen(),
      ),
      GoRoute(
        path: '/spending',
        builder: (context, state) => const SpendingDashboardScreen(),
      ),
      GoRoute(
        path: '/vault-auth',
        builder: (context, state) {
          final mode = state.extra as VaultAuthMode? ?? VaultAuthMode.verify;
          return VaultAuthScreen(mode: mode);
        },
      ),
    ],
  );
}

// Keep for backward compatibility with tests that import appRouter
final appRouter = createRouter();
