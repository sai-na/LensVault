import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/repositories/receipt_repository.dart';
import 'package:lens_vault/domain/entities/receipt.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/presentation/screens/spending_dashboard_screen.dart';

class FakeReceiptRepository extends Fake implements ReceiptRepository {
  final List<Receipt> receiptsToReturn;
  FakeReceiptRepository(this.receiptsToReturn);

  @override
  Future<List<Receipt>> getAllReceipts() async => receiptsToReturn;
}

void main() {
  group('SpendingDashboardScreen', () {
    testWidgets('shows empty state when no receipts', (tester) async {
      final fakeRepo = FakeReceiptRepository([]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('No receipts yet'), findsOneWidget);
      expect(find.text('Scan receipts to see spending insights'),
          findsOneWidget);
    });

    testWidgets('shows summary card with receipt data', (tester) async {
      final receipts = [
        Receipt(
          id: 1,
          scanId: 1,
          storeName: 'Store A',
          date: DateTime.now(),
          total: 25.50,
          category: ReceiptCategory.groceries,
        ),
        Receipt(
          id: 2,
          scanId: 2,
          storeName: 'Store B',
          date: DateTime.now(),
          total: 14.50,
          category: ReceiptCategory.dining,
        ),
      ];
      final fakeRepo = FakeReceiptRepository(receipts);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('\$40.00'), findsOneWidget); // total
      expect(find.text('2'), findsOneWidget); // receipt count
      expect(find.text('\$20.00'), findsOneWidget); // avg
      expect(find.text('\$25.50'), findsWidgets); // highest + top stores
    });

    testWidgets('shows date range filter chips', (tester) async {
      final fakeRepo = FakeReceiptRepository([
        Receipt(
          id: 1,
          scanId: 1,
          storeName: 'Test',
          date: DateTime.now(),
          total: 10.0,
          category: ReceiptCategory.other,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('1M'), findsOneWidget);
      expect(find.text('3M'), findsOneWidget);
      expect(find.text('6M'), findsOneWidget);
      expect(find.text('1Y'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
    });

    testWidgets('shows top stores section', (tester) async {
      final receipts = [
        Receipt(
          id: 1,
          scanId: 1,
          storeName: 'Walmart',
          date: DateTime.now(),
          total: 50.0,
          category: ReceiptCategory.groceries,
        ),
        Receipt(
          id: 2,
          scanId: 2,
          storeName: 'Target',
          date: DateTime.now(),
          total: 30.0,
          category: ReceiptCategory.shopping,
        ),
      ];
      final fakeRepo = FakeReceiptRepository(receipts);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Walmart'), findsOneWidget);
      expect(find.text('Target'), findsOneWidget);
      expect(find.text('Top Stores'), findsOneWidget);
    });

    testWidgets('shows Overview and Receipts tabs', (tester) async {
      final fakeRepo = FakeReceiptRepository([
        Receipt(
          id: 1,
          scanId: 1,
          storeName: 'Test',
          date: DateTime.now(),
          total: 10.0,
          category: ReceiptCategory.other,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Receipts'), findsWidgets); // tab + summary label
    });

    testWidgets('shows category filter chips', (tester) async {
      final fakeRepo = FakeReceiptRepository([
        Receipt(
          id: 1,
          scanId: 1,
          storeName: 'Test',
          date: DateTime.now(),
          total: 10.0,
          category: ReceiptCategory.other,
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receiptRepositoryProvider
                .overrideWith((ref) => Future.value(fakeRepo)),
          ],
          child: const MaterialApp(
            home: SpendingDashboardScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Dining'), findsOneWidget);
      expect(find.text('Shopping'), findsOneWidget);
    });
  });
}
