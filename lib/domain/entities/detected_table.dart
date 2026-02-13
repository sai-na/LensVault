import 'package:csv/csv.dart';

class DetectedTable {
  final List<String> headers;
  final List<List<String>> rows;

  const DetectedTable({
    required this.headers,
    required this.rows,
  });

  int get columnCount => headers.length;
  int get rowCount => rows.length;
  bool get isEmpty => rows.isEmpty && headers.every((h) => h.isEmpty);

  List<List<String>> toGrid() {
    return [headers, ...rows];
  }

  String toCsv() {
    return const ListToCsvConverter().convert(toGrid());
  }
}
