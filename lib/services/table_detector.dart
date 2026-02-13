import 'package:lens_vault/domain/entities/detected_table.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

class TableDetector {
  /// Minimum number of rows required to consider it a table.
  static const int _minRows = 2;

  /// Minimum number of columns required to consider it a table.
  static const int _minColumns = 2;

  /// Detects a table structure from OCR text blocks by analyzing
  /// their bounding box positions. Returns null if no table found.
  DetectedTable? detectTable(List<OcrTextBlock> blocks) {
    if (blocks.length < _minRows * _minColumns) return null;

    // Step 1: Cluster blocks into rows by Y position
    final rowGroups = _clusterByY(blocks);
    if (rowGroups.length < _minRows) return null;

    // Step 2: Sort each row by X position
    for (final row in rowGroups) {
      row.sort((a, b) => a.left.compareTo(b.left));
    }

    // Step 3: Determine column boundaries
    final columnBoundaries = _findColumnBoundaries(rowGroups);
    if (columnBoundaries.length < _minColumns) return null;

    // Step 4: Build grid
    final grid = _buildGrid(rowGroups, columnBoundaries);
    if (grid.isEmpty) return null;

    // Use first row as headers
    final headers = grid.first;
    final rows = grid.skip(1).toList();

    return DetectedTable(headers: headers, rows: rows);
  }

  /// Quick check if text blocks look like they could form a table.
  bool looksLikeTable(List<OcrTextBlock> blocks) {
    if (blocks.length < _minRows * _minColumns) return false;

    final rowGroups = _clusterByY(blocks);
    if (rowGroups.length < _minRows) return false;

    // Check that at least _minRows have _minColumns items
    int qualifyingRows = 0;
    for (final row in rowGroups) {
      if (row.length >= _minColumns) qualifyingRows++;
    }

    return qualifyingRows >= _minRows;
  }

  /// Clusters text blocks into rows based on Y-coordinate proximity.
  /// Blocks with similar top positions are grouped together.
  List<List<OcrTextBlock>> _clusterByY(List<OcrTextBlock> blocks) {
    if (blocks.isEmpty) return [];

    // Sort by top coordinate
    final sorted = List<OcrTextBlock>.from(blocks)
      ..sort((a, b) => a.top.compareTo(b.top));

    // Calculate adaptive threshold based on average block height
    final avgHeight =
        sorted.map((b) => b.height).reduce((a, b) => a + b) / sorted.length;
    final threshold = avgHeight * 0.5;

    final rows = <List<OcrTextBlock>>[];
    var currentRow = <OcrTextBlock>[sorted.first];
    var currentRowCenter = sorted.first.top + sorted.first.height / 2;

    for (int i = 1; i < sorted.length; i++) {
      final block = sorted[i];
      final blockCenter = block.top + block.height / 2;

      if ((blockCenter - currentRowCenter).abs() <= threshold) {
        currentRow.add(block);
      } else {
        rows.add(currentRow);
        currentRow = [block];
        currentRowCenter = blockCenter;
      }
    }
    rows.add(currentRow);

    return rows;
  }

  /// Finds column boundaries by analyzing X positions across all rows.
  /// Returns sorted list of column left-edge X positions.
  List<double> _findColumnBoundaries(List<List<OcrTextBlock>> rowGroups) {
    // Collect all X positions from blocks
    final allXPositions = <double>[];
    for (final row in rowGroups) {
      for (final block in row) {
        allXPositions.add(block.left);
      }
    }
    allXPositions.sort();

    if (allXPositions.isEmpty) return [];

    // Cluster X positions to find column boundaries
    final avgWidth = rowGroups
            .expand((r) => r)
            .map((b) => b.width)
            .reduce((a, b) => a + b) /
        rowGroups.expand((r) => r).length;
    final xThreshold = avgWidth * 0.5;

    final boundaries = <double>[allXPositions.first];
    for (int i = 1; i < allXPositions.length; i++) {
      if (allXPositions[i] - boundaries.last > xThreshold) {
        boundaries.add(allXPositions[i]);
      }
    }

    return boundaries;
  }

  /// Builds a 2D string grid by assigning each block to the nearest column.
  List<List<String>> _buildGrid(
    List<List<OcrTextBlock>> rowGroups,
    List<double> columnBoundaries,
  ) {
    final grid = <List<String>>[];

    for (final row in rowGroups) {
      final cells = List.filled(columnBoundaries.length, '');

      for (final block in row) {
        // Find the nearest column boundary
        int bestCol = 0;
        double bestDist = double.infinity;
        for (int c = 0; c < columnBoundaries.length; c++) {
          final dist = (block.left - columnBoundaries[c]).abs();
          if (dist < bestDist) {
            bestDist = dist;
            bestCol = c;
          }
        }

        // Append to existing cell content if multiple blocks map to same cell
        if (cells[bestCol].isEmpty) {
          cells[bestCol] = block.text;
        } else {
          cells[bestCol] = '${cells[bestCol]} ${block.text}';
        }
      }

      grid.add(cells);
    }

    return grid;
  }
}
