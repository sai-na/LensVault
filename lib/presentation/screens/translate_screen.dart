import 'package:flutter/material.dart';
import 'package:lens_vault/services/clipboard_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:lens_vault/services/translation_service.dart';

final translationServiceProvider = Provider<TranslationService>((ref) {
  final service = TranslationService();
  ref.onDispose(() => service.dispose());
  return service;
});

class TranslateScreen extends ConsumerStatefulWidget {
  final String? initialText;

  const TranslateScreen({super.key, this.initialText});

  @override
  ConsumerState<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends ConsumerState<TranslateScreen> {
  late TextEditingController _sourceController;
  String _translatedText = '';
  TranslateLanguage _sourceLanguage = TranslateLanguage.english;
  TranslateLanguage _targetLanguage = TranslateLanguage.spanish;
  bool _isTranslating = false;
  bool _isDownloading = false;
  bool _modelsReady = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sourceController = TextEditingController(text: widget.initialText ?? '');
    _checkModels();
  }

  Future<void> _checkModels() async {
    final service = ref.read(translationServiceProvider);
    final srcReady = await service.isModelDownloaded(_sourceLanguage);
    final tgtReady = await service.isModelDownloaded(_targetLanguage);
    if (mounted) {
      setState(() => _modelsReady = srcReady && tgtReady);
    }
  }

  @override
  void dispose() {
    _sourceController.dispose();
    super.dispose();
  }

  Future<void> _translate() async {
    final text = _sourceController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isTranslating = true;
      _error = null;
    });

    final service = ref.read(translationServiceProvider);

    try {
      // Check if models are downloaded
      final srcReady = await service.isModelDownloaded(_sourceLanguage);
      final tgtReady = await service.isModelDownloaded(_targetLanguage);

      if (!srcReady || !tgtReady) {
        if (!mounted) return;

        final shouldDownload = await _showDownloadDialog(
          srcReady ? null : _sourceLanguage,
          tgtReady ? null : _targetLanguage,
        );

        if (shouldDownload != true) {
          setState(() => _isTranslating = false);
          return;
        }

        setState(() => _isDownloading = true);

        if (!srcReady) {
          final ok = await service.downloadModel(_sourceLanguage);
          if (!ok) {
            setState(() {
              _error = 'Failed to download ${translateLanguageName(_sourceLanguage)} model';
              _isTranslating = false;
              _isDownloading = false;
            });
            return;
          }
        }
        if (!tgtReady) {
          final ok = await service.downloadModel(_targetLanguage);
          if (!ok) {
            setState(() {
              _error = 'Failed to download ${translateLanguageName(_targetLanguage)} model';
              _isTranslating = false;
              _isDownloading = false;
            });
            return;
          }
        }

        setState(() => _isDownloading = false);
      }

      final result = await service.translate(text, _sourceLanguage, _targetLanguage);

      if (!mounted) return;
      setState(() {
        _translatedText = result;
        _isTranslating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Translation failed: $e';
        _isTranslating = false;
        _isDownloading = false;
      });
    }
  }

  Future<bool?> _showDownloadDialog(
    TranslateLanguage? source,
    TranslateLanguage? target,
  ) {
    final names = [
      if (source != null) translateLanguageName(source),
      if (target != null) translateLanguageName(target),
    ].join(' and ');

    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Download Language Models'),
        content: Text(
          'The $names language model(s) need to be downloaded for offline translation. Download now?',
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
  }

  void _swapLanguages() {
    setState(() {
      final temp = _sourceLanguage;
      _sourceLanguage = _targetLanguage;
      _targetLanguage = temp;

      // Swap text too if there's a translation
      if (_translatedText.isNotEmpty) {
        _sourceController.text = _translatedText;
        _translatedText = '';
      }
    });
  }

  Future<void> _copyTranslation() async {
    if (_translatedText.isEmpty) return;
    final msg = await ClipboardService.copyWithAutoClear(_translatedText);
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
    final service = ref.read(translationServiceProvider);
    final languages = service.availableLanguages;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Translate'),
        actions: [
          if (_translatedText.isNotEmpty)
            IconButton(
              key: const ValueKey('copy_translation'),
              icon: const Icon(Icons.copy),
              tooltip: 'Copy translation',
              onPressed: _copyTranslation,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Language selector row
            Row(
              children: [
                Expanded(
                  child: _LanguageDropdown(
                    key: const ValueKey('source_language'),
                    label: 'From',
                    value: _sourceLanguage,
                    languages: languages,
                    onChanged: (lang) {
                      setState(() => _sourceLanguage = lang);
                      _checkModels();
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: IconButton(
                    key: const ValueKey('swap_languages'),
                    icon: const Icon(Icons.swap_horiz),
                    tooltip: 'Swap languages',
                    onPressed: _swapLanguages,
                  ),
                ),
                Expanded(
                  child: _LanguageDropdown(
                    key: const ValueKey('target_language'),
                    label: 'To',
                    value: _targetLanguage,
                    languages: languages,
                    onChanged: (lang) {
                      setState(() => _targetLanguage = lang);
                      _checkModels();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Source text
            TextField(
              key: const ValueKey('source_text'),
              controller: _sourceController,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: 'Source text',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 16),

            // Model download hint
            if (!_modelsReady && !_isDownloading)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.download,
                            size: 20,
                            color: theme.colorScheme.onSecondaryContainer),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Language models need to be downloaded for offline use',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Translate button
            FilledButton.icon(
              key: const ValueKey('translate_button'),
              onPressed: (_isTranslating || _isDownloading)
                  ? null
                  : _translate,
              icon: _isTranslating || _isDownloading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.translate),
              label: Text(_isDownloading
                  ? 'Downloading models...'
                  : _isTranslating
                      ? 'Translating...'
                      : 'Translate'),
            ),
            const SizedBox(height: 16),

            // Error
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),

            // Translated text
            if (_translatedText.isNotEmpty)
              Container(
                key: const ValueKey('translated_text'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.translate,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          translateLanguageName(_targetLanguage),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _translatedText,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LanguageDropdown extends StatelessWidget {
  final String label;
  final TranslateLanguage value;
  final List<TranslateLanguage> languages;
  final ValueChanged<TranslateLanguage> onChanged;

  const _LanguageDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.languages,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<TranslateLanguage>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        isDense: true,
      ),
      items: languages
          .map((lang) => DropdownMenuItem(
                value: lang,
                child: Text(
                  translateLanguageName(lang),
                  overflow: TextOverflow.ellipsis,
                ),
              ))
          .toList(),
      onChanged: (lang) {
        if (lang != null) onChanged(lang);
      },
    );
  }
}
