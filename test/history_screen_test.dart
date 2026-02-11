import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/history_screen.dart';

void main() {
  group('HistoryScreen', () {
    testWidgets('shows empty state when no scans', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allScansProvider.overrideWith(
              (ref) => Stream.value(<ScanResult>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No scans yet'), findsOneWidget);
      expect(find.text('Start Scanning'), findsOneWidget);
    });

    testWidgets('shows view toggle button', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allScansProvider.overrideWith(
              (ref) => Stream.value(<ScanResult>[]),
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
            allScansProvider.overrideWith(
              (ref) => Stream.value(<ScanResult>[]),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('scan_fab')), findsOneWidget);
    });

    testWidgets('shows scan items when data exists', (tester) async {
      final scans = [
        ScanResult(
          id: '1',
          imagePath: '/tmp/test.jpg',
          extractedText: 'Test document text',
          textBlocks: const [],
          createdAt: DateTime.now(),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allScansProvider.overrideWith(
              (ref) => Stream.value(scans),
            ),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No scans yet'), findsNothing);
    });
  });
}
