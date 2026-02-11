import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/main.dart';

void main() {
  testWidgets('App launches with LensVault title', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: LensVaultApp()));
    await tester.pumpAndSettle();

    expect(find.text('LensVault'), findsOneWidget);
    expect(find.text('Welcome to LensVault'), findsOneWidget);
  });
}
