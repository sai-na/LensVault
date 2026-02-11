import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/history_screen.dart';

void main() {
  group('HistoryScreen', () {
    testWidgets('shows empty state when no projects', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allProjectsProvider.overrideWith(
              (ref) => Stream.value(<Project>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No projects yet'), findsOneWidget);
      expect(find.text('Start Scanning'), findsOneWidget);
    });

    testWidgets('shows view toggle button', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allProjectsProvider.overrideWith(
              (ref) => Stream.value(<Project>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('view_toggle')), findsOneWidget);
    });

    testWidgets('shows FAB for new scan', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allProjectsProvider.overrideWith(
              (ref) => Stream.value(<Project>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('scan_fab')), findsOneWidget);
    });

    testWidgets('shows project cards when data exists', (tester) async {
      final projects = [
        Project(
          id: 1,
          name: 'My Document',
          createdAt: DateTime.now(),
          scanCount: 3,
          scans: [
            ScanResult(
              id: '1',
              imagePath: '/tmp/test.jpg',
              extractedText: 'text',
              textBlocks: const [],
              createdAt: DateTime.now(),
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allProjectsProvider.overrideWith(
              (ref) => Stream.value(projects),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No projects yet'), findsNothing);
      expect(find.text('My Document'), findsOneWidget);
    });

    testWidgets('shows title as Projects', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allProjectsProvider.overrideWith(
              (ref) => Stream.value(<Project>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Projects'), findsOneWidget);
    });
  });
}
