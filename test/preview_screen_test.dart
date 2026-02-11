import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/presentation/screens/preview_screen.dart';

void main() {
  group('PreviewScreen', () {
    testWidgets('renders with single image path', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PreviewScreen(imagePaths: ['/tmp/test_image.jpg']),
        ),
      );

      expect(find.text('Scanned Document'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
    });

    testWidgets('shows page indicator for multiple images', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PreviewScreen(
            imagePaths: ['/tmp/img1.jpg', '/tmp/img2.jpg', '/tmp/img3.jpg'],
          ),
        ),
      );

      expect(find.text('Page 1 of 3'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
    });
  });
}
