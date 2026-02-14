import 'package:flutter/material.dart';
import 'package:lens_vault/services/clipboard_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    hide Ink;
import 'package:lens_vault/services/handwriting_service.dart';

final handwritingServiceProvider = Provider<HandwritingService>((ref) {
  final service = HandwritingService();
  ref.onDispose(() => service.dispose());
  return service;
});

class HandwritingScreen extends ConsumerStatefulWidget {
  const HandwritingScreen({super.key});

  @override
  ConsumerState<HandwritingScreen> createState() => _HandwritingScreenState();
}

class _HandwritingScreenState extends ConsumerState<HandwritingScreen> {
  final List<Stroke> _strokes = [];
  Stroke? _currentStroke;
  String _recognizedText = '';
  String _selectedLanguage = 'en';
  bool _isRecognizing = false;
  bool _isDownloading = false;
  String? _error;

  void _onPanStart(DragStartDetails details) {
    final stroke = Stroke();
    stroke.points.add(StrokePoint(
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      t: DateTime.now().millisecondsSinceEpoch,
    ));
    setState(() => _currentStroke = stroke);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_currentStroke == null) return;
    _currentStroke!.points.add(StrokePoint(
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      t: DateTime.now().millisecondsSinceEpoch,
    ));
    setState(() {});
  }

  void _onPanEnd(DragEndDetails details) {
    if (_currentStroke == null) return;
    setState(() {
      _strokes.add(_currentStroke!);
      _currentStroke = null;
    });
  }

  void _clearCanvas() {
    setState(() {
      _strokes.clear();
      _currentStroke = null;
      _recognizedText = '';
      _error = null;
    });
  }

  void _undoStroke() {
    if (_strokes.isEmpty) return;
    setState(() {
      _strokes.removeLast();
      _recognizedText = '';
    });
  }

  Future<void> _recognize() async {
    if (_strokes.isEmpty) return;

    setState(() {
      _isRecognizing = true;
      _error = null;
    });

    final service = ref.read(handwritingServiceProvider);

    try {
      final ready = await service.isModelDownloaded(_selectedLanguage);

      if (!ready) {
        if (!mounted) return;

        final langName =
            handwritingLanguages[_selectedLanguage] ?? _selectedLanguage;
        final shouldDownload = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Download Language Model'),
            content: Text(
              'The $langName handwriting model needs to be downloaded. Download now?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Download'),
              ),
            ],
          ),
        );

        if (shouldDownload != true) {
          setState(() => _isRecognizing = false);
          return;
        }

        setState(() => _isDownloading = true);

        final ok = await service.downloadModel(_selectedLanguage);
        if (!ok) {
          setState(() {
            _error = 'Failed to download model';
            _isRecognizing = false;
            _isDownloading = false;
          });
          return;
        }

        setState(() => _isDownloading = false);
      }

      final candidates = await service.recognize(_strokes, _selectedLanguage);

      if (!mounted) return;
      setState(() {
        _recognizedText =
            candidates.isNotEmpty ? candidates.first.text : 'No text recognized';
        _isRecognizing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Recognition failed: $e';
        _isRecognizing = false;
        _isDownloading = false;
      });
    }
  }

  Future<void> _copyText() async {
    if (_recognizedText.isEmpty) return;
    final msg = await ClipboardService.copyWithAutoClear(_recognizedText);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = ref.read(handwritingServiceProvider);
    final languages = service.availableLanguages;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Handwriting'),
        actions: [
          if (_recognizedText.isNotEmpty)
            IconButton(
              key: const ValueKey('copy_text'),
              icon: const Icon(Icons.copy),
              tooltip: 'Copy text',
              onPressed: _copyText,
            ),
        ],
      ),
      body: Column(
        children: [
          // Language selector + actions
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: const ValueKey('language_selector'),
                    initialValue: _selectedLanguage,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Language',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      isDense: true,
                    ),
                    items: languages
                        .map((e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value,
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (code) {
                      if (code != null) setState(() => _selectedLanguage = code);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const ValueKey('undo_button'),
                  icon: const Icon(Icons.undo),
                  tooltip: 'Undo',
                  onPressed: _strokes.isNotEmpty ? _undoStroke : null,
                ),
                IconButton(
                  key: const ValueKey('clear_button'),
                  icon: const Icon(Icons.clear),
                  tooltip: 'Clear',
                  onPressed: _strokes.isNotEmpty ? _clearCanvas : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Drawing canvas
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      GestureDetector(
                        onPanStart: _onPanStart,
                        onPanUpdate: _onPanUpdate,
                        onPanEnd: _onPanEnd,
                        child: CustomPaint(
                          key: const ValueKey('drawing_canvas'),
                          painter: _StrokePainter(
                            strokes: _strokes,
                            currentStroke: _currentStroke,
                            color: theme.colorScheme.primary,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                      if (_strokes.isEmpty && _currentStroke == null)
                        Center(
                          child: Text(
                            'Write here',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Recognize button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              key: const ValueKey('recognize_button'),
              onPressed:
                  (_isRecognizing || _isDownloading || _strokes.isEmpty)
                      ? null
                      : _recognize,
              icon: _isRecognizing || _isDownloading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_fix_high),
              label: Text(_isDownloading
                  ? 'Downloading model...'
                  : _isRecognizing
                      ? 'Recognizing...'
                      : 'Recognize'),
            ),
          ),
          const SizedBox(height: 8),

          // Error
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),

          // Recognized text
          if (_recognizedText.isNotEmpty)
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Container(
                  key: const ValueKey('recognized_text'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color:
                          theme.colorScheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.text_fields,
                              size: 16,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Recognized Text',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: SelectableText(
                          _recognizedText,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (_recognizedText.isEmpty) const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  final List<Stroke> strokes;
  final Stroke? currentStroke;
  final Color color;

  _StrokePainter({
    required this.strokes,
    required this.currentStroke,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      _drawStroke(canvas, stroke, paint);
    }
    if (currentStroke != null) {
      _drawStroke(canvas, currentStroke!, paint);
    }
  }

  void _drawStroke(Canvas canvas, Stroke stroke, Paint paint) {
    if (stroke.points.length < 2) {
      if (stroke.points.length == 1) {
        canvas.drawCircle(
          Offset(stroke.points.first.x, stroke.points.first.y),
          1.5,
          paint..style = PaintingStyle.fill,
        );
        paint.style = PaintingStyle.stroke;
      }
      return;
    }

    final path = Path();
    path.moveTo(stroke.points.first.x, stroke.points.first.y);
    for (var i = 1; i < stroke.points.length; i++) {
      path.lineTo(stroke.points[i].x, stroke.points[i].y);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _StrokePainter oldDelegate) => true;
}
