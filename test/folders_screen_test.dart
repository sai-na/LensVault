import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/folders_screen.dart';

void main() {
  group('FoldersScreen', () {
    testWidgets('shows title and FAB', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allFoldersProvider.overrideWith(
              (ref) => Stream.value(<Folder>[]),
            ),
          ],
          child: const MaterialApp(home: FoldersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Folders'), findsOneWidget);
      expect(find.byKey(const ValueKey('add_folder_fab')), findsOneWidget);
    });

    testWidgets('shows folder cards when data exists', (tester) async {
      final folders = [
        Folder(
          id: 1,
          name: 'Documents',
          createdAt: DateTime.now(),
          isDefault: true,
          scanCount: 5,
        ),
        Folder(
          id: 2,
          name: 'Receipts',
          createdAt: DateTime.now(),
          isDefault: true,
          scanCount: 3,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allFoldersProvider.overrideWith(
              (ref) => Stream.value(folders),
            ),
          ],
          child: const MaterialApp(home: FoldersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Receipts'), findsOneWidget);
      expect(find.text('5 items'), findsOneWidget);
      expect(find.text('3 items'), findsOneWidget);
    });

    testWidgets('shows empty state when no folders', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            allFoldersProvider.overrideWith(
              (ref) => Stream.value(<Folder>[]),
            ),
          ],
          child: const MaterialApp(home: FoldersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No folders'), findsOneWidget);
    });
  });

  group('Folder entity', () {
    test('availableIcons has at least 10 options', () {
      expect(Folder.availableIcons.length, greaterThanOrEqualTo(10));
    });

    test('availableColors has at least 8 options', () {
      expect(Folder.availableColors.length, greaterThanOrEqualTo(8));
    });

    test('icon and color getters work', () {
      final folder = Folder(
        id: 1,
        name: 'Test',
        iconCodePoint: 0xe2c7,
        colorValue: 0xFF6750A4,
        createdAt: DateTime.now(),
      );
      expect(folder.icon, isA<IconData>());
      expect(folder.color, isA<Color>());
    });
  });
}
