import 'package:flutter/material.dart';

class Folder {
  final int id;
  final String name;
  final int iconCodePoint;
  final int colorValue;
  final bool isDefault;
  final bool isVault;
  final DateTime createdAt;
  final int scanCount;

  const Folder({
    required this.id,
    required this.name,
    this.iconCodePoint = 0xe2c7, // Icons.folder
    this.colorValue = 0xFF6750A4, // primary purple
    this.isDefault = false,
    this.isVault = false,
    required this.createdAt,
    this.scanCount = 0,
  });

  IconData get icon => IconData(iconCodePoint, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);

  /// Pre-defined folder icons for the icon picker.
  static const availableIcons = [
    Icons.folder,
    Icons.description,
    Icons.receipt_long,
    Icons.contact_page,
    Icons.work,
    Icons.school,
    Icons.home,
    Icons.medical_services,
    Icons.flight,
    Icons.restaurant,
    Icons.shopping_bag,
    Icons.attach_money,
    Icons.photo_camera,
    Icons.bookmark,
    Icons.star,
    Icons.lock,
  ];

  /// Pre-defined folder colors for the color picker.
  static const availableColors = [
    Color(0xFF6750A4), // Purple
    Color(0xFF625B71), // Secondary
    Color(0xFF7D5260), // Tertiary
    Color(0xFF1E88E5), // Blue
    Color(0xFF43A047), // Green
    Color(0xFFFB8C00), // Orange
    Color(0xFFE53935), // Red
    Color(0xFF00ACC1), // Cyan
    Color(0xFF8E24AA), // Deep Purple
    Color(0xFF546E7A), // Blue Grey
    Color(0xFF6D4C41), // Brown
    Color(0xFFD81B60), // Pink
  ];
}
