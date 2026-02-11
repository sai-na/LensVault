import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';

class ImageEditService {
  /// Opens the native crop/rotate UI for the given image.
  /// Returns the cropped image path, or null if cancelled.
  Future<String?> cropAndRotate(String imagePath) async {
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: imagePath,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust Document',
            toolbarColor: const Color(0xFF1A73E8),
            toolbarWidgetColor: Colors.white,
            activeControlsWidgetColor: const Color(0xFF1A73E8),
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
            hideBottomControls: false,
          ),
        ],
      );
      return croppedFile?.path;
    } catch (e) {
      debugPrint('Crop error: $e');
      return null;
    }
  }
}
