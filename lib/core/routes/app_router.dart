import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lens_vault/presentation/screens/camera_screen.dart';
import 'package:lens_vault/presentation/screens/home_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/camera',
      builder: (context, state) => const CameraScreen(),
    ),
    GoRoute(
      path: '/preview',
      builder: (context, state) {
        final imagePath = state.extra as String;
        return PreviewPlaceholder(imagePath: imagePath);
      },
    ),
  ],
);

/// Temporary placeholder until the preview/results screen is built.
class PreviewPlaceholder extends StatelessWidget {
  final String imagePath;
  const PreviewPlaceholder({super.key, required this.imagePath});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Preview')),
      body: Center(
        child: Text('Captured: $imagePath'),
      ),
    );
  }
}
