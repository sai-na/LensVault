import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/presentation/screens/qr_generator_screen.dart';

void main() {
  group('QrGeneratorScreen', () {
    testWidgets('shows input field and generate button', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: QrGeneratorScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('qr_input')), findsOneWidget);
      expect(find.byKey(const ValueKey('generate_button')), findsOneWidget);
    });

    testWidgets('generates QR code when text is entered', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: QrGeneratorScreen()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('qr_input')),
        'https://example.com',
      );
      await tester.tap(find.byKey(const ValueKey('generate_button')));
      await tester.pumpAndSettle();

      // Save and share buttons appear after generation
      expect(find.byKey(const ValueKey('save_qr')), findsOneWidget);
      expect(find.byKey(const ValueKey('share_qr')), findsOneWidget);
    });

    testWidgets('does not generate QR for empty input', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: QrGeneratorScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('generate_button')));
      await tester.pumpAndSettle();

      // Save/share buttons should NOT appear
      expect(find.byKey(const ValueKey('save_qr')), findsNothing);
      expect(find.byKey(const ValueKey('share_qr')), findsNothing);
    });

    testWidgets('shows title in app bar', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: QrGeneratorScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Generate QR Code'), findsOneWidget);
    });
  });
}
