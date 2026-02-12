import 'package:go_router/go_router.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/screens/camera_screen.dart';
import 'package:lens_vault/presentation/screens/history_screen.dart';
import 'package:lens_vault/presentation/screens/home_screen.dart';
import 'package:lens_vault/presentation/screens/preview_screen.dart';
import 'package:lens_vault/presentation/screens/project_detail_screen.dart';
import 'package:lens_vault/presentation/screens/business_card_view_screen.dart';
import 'package:lens_vault/presentation/screens/receipt_view_screen.dart';
import 'package:lens_vault/presentation/screens/results_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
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
        final scanResult = state.extra as ScanResult;
        return ReceiptViewScreen(scanResult: scanResult);
      },
    ),
    GoRoute(
      path: '/business-card',
      builder: (context, state) {
        final scanResult = state.extra as ScanResult;
        return BusinessCardViewScreen(scanResult: scanResult);
      },
    ),
  ],
);
