import 'package:lens_vault/domain/entities/scan_result.dart';

class Project {
  final int id;
  final String name;
  final DateTime createdAt;
  final List<ScanResult> scans;
  final int scanCount;
  final int? folderId;

  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    this.scans = const [],
    this.scanCount = 0,
    this.folderId,
  });

  String? get firstImagePath =>
      scans.isNotEmpty ? scans.first.imagePath : null;
}
