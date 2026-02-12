import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/presentation/providers/database_provider.dart';
import 'package:lens_vault/services/image_encryption_service.dart';

class EncryptedImage extends ConsumerStatefulWidget {
  final String imagePath;
  final BoxFit fit;
  final double? width;
  final double? height;

  const EncryptedImage({
    super.key,
    required this.imagePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  ConsumerState<EncryptedImage> createState() => _EncryptedImageState();
}

class _EncryptedImageState extends ConsumerState<EncryptedImage> {
  Uint8List? _decryptedBytes;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(EncryptedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    if (!ImageEncryptionService.isEncrypted(widget.imagePath)) {
      // Plain image — no decryption needed
      setState(() {
        _decryptedBytes = null;
        _loading = false;
        _error = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = false;
    });

    try {
      final service = ref.read(imageEncryptionServiceProvider);
      final bytes = await service.decryptImage(widget.imagePath);
      if (mounted) {
        setState(() {
          _decryptedBytes = bytes;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (_error) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      );
    }

    if (_decryptedBytes != null) {
      return Image.memory(
        _decryptedBytes!,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
      );
    }

    // Plain (unencrypted) image
    return Image.file(
      File(widget.imagePath),
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
    );
  }
}
