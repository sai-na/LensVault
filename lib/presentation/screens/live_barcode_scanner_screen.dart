import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lens_vault/services/barcode_service.dart';
import 'package:permission_handler/permission_handler.dart';

class LiveBarcodeScannerScreen extends StatefulWidget {
  const LiveBarcodeScannerScreen({super.key});

  @override
  State<LiveBarcodeScannerScreen> createState() =>
      _LiveBarcodeScannerScreenState();
}

class _LiveBarcodeScannerScreenState extends State<LiveBarcodeScannerScreen> {
  CameraController? _controller;
  bool _isProcessing = false;
  bool _detected = false;
  bool _permissionDenied = false;
  late final BarcodeService _barcodeService;

  @override
  void initState() {
    super.initState();
    _barcodeService = BarcodeService();
    _requestCameraAndInit();
  }

  Future<void> _requestCameraAndInit() async {
    final status = await Permission.camera.request();
    if (!mounted) return;

    if (status.isGranted) {
      _initCamera();
    } else {
      setState(() => _permissionDenied = true);
    }
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }

    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    final controller = CameraController(
      back,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );

    try {
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      _controller = controller;
      setState(() {});
      controller.startImageStream(_processImage);
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _processImage(CameraImage image) async {
    if (_isProcessing || _detected) return;
    _isProcessing = true;

    try {
      final inputImage = _convertCameraImage(image);
      if (inputImage == null) return;

      final results = await _barcodeService.scanInputImage(inputImage);
      if (results.isNotEmpty && mounted && !_detected) {
        _detected = true;
        await _controller?.stopImageStream();
        HapticFeedback.mediumImpact();
        if (mounted) {
          Navigator.pop(context, results.first);
        }
      }
    } finally {
      _isProcessing = false;
    }
  }

  InputImage? _convertCameraImage(CameraImage image) {
    final camera = _controller;
    if (camera == null) return null;

    final sensorOrientation = camera.description.sensorOrientation;
    final rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    if (rotation == null) return null;

    final format = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    final results = await _barcodeService.scanImage(picked.path);
    if (!mounted) return;

    if (results.isNotEmpty) {
      _detected = true;
      await _controller?.stopImageStream();
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, results.first);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No barcode detected in image'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _barcodeService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Camera preview or permission denied
          if (_permissionDenied)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.camera_alt_outlined,
                        color: Colors.white54, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Camera permission is required to scan barcodes',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => openAppSettings(),
                      child: const Text('Open Settings'),
                    ),
                  ],
                ),
              ),
            )
          else if (controller != null && controller.value.isInitialized)
            Center(child: CameraPreview(controller))
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),

          // Scan overlay (only when camera is active)
          if (!_permissionDenied) _ScanOverlay(theme: theme),

          // Back button
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 8,
            child: IconButton(
              icon:
                  const Icon(Icons.arrow_back, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          // Bottom bar: hint text + gallery button
          if (!_permissionDenied)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Point camera at QR code or barcode',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: Colors.white,
                          shadows: [
                            const Shadow(
                                blurRadius: 8, color: Colors.black54),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      IconButton.filled(
                        onPressed: _pickFromGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        tooltip: 'Import from Gallery',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white24,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScanOverlay extends StatelessWidget {
  final ThemeData theme;

  const _ScanOverlay({required this.theme});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ScanOverlayPainter(
        borderColor: theme.colorScheme.primary,
      ),
    );
  }
}

class _ScanOverlayPainter extends CustomPainter {
  final Color borderColor;

  _ScanOverlayPainter({required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final scanSize = size.width * 0.7;
    final left = (size.width - scanSize) / 2;
    final top = (size.height - scanSize) / 2;
    final scanRect = Rect.fromLTWH(left, top, scanSize, scanSize);

    // Dark overlay with cutout
    final overlayPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(scanRect, const Radius.circular(16)))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black54,
    );

    // Corner brackets
    final cornerLength = scanSize * 0.12;
    final paint = Paint()
      ..color = borderColor
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final r = 16.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + cornerLength)
        ..lineTo(left, top + r)
        ..quadraticBezierTo(left, top, left + r, top)
        ..lineTo(left + cornerLength, top),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(left + scanSize - cornerLength, top)
        ..lineTo(left + scanSize - r, top)
        ..quadraticBezierTo(left + scanSize, top, left + scanSize, top + r)
        ..lineTo(left + scanSize, top + cornerLength),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + scanSize - cornerLength)
        ..lineTo(left, top + scanSize - r)
        ..quadraticBezierTo(left, top + scanSize, left + r, top + scanSize)
        ..lineTo(left + cornerLength, top + scanSize),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(left + scanSize - cornerLength, top + scanSize)
        ..lineTo(left + scanSize - r, top + scanSize)
        ..quadraticBezierTo(
            left + scanSize, top + scanSize, left + scanSize, top + scanSize - r)
        ..lineTo(left + scanSize, top + scanSize - cornerLength),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
