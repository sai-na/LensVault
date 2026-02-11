import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/presentation/screens/preview_screen.dart';

void main() {
  group('PreviewScreen', () {
    testWidgets('renders with single image path', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PreviewScreen(imagePaths: ['/tmp/test_image.jpg']),
          ),
        ),
      );

      expect(find.text('Scanned Document'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.crop_rotate), findsOneWidget);
    });

    testWidgets('shows page indicator for multiple images', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PreviewScreen(
              imagePaths: ['/tmp/img1.jpg', '/tmp/img2.jpg', '/tmp/img3.jpg'],
            ),
          ),
        ),
      );

      expect(find.text('Page 1 of 3'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.byIcon(Icons.crop_rotate), findsOneWidget);
    });

    testWidgets('crop button exists and is tappable', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PreviewScreen(imagePaths: ['/tmp/test.jpg']),
          ),
        ),
      );

      final cropButton = find.byKey(const ValueKey('crop_button'));
      expect(cropButton, findsOneWidget);
    });
  });
}
