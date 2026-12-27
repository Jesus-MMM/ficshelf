import 'package:flutter/material.dart';
import '../../core/constants/translation_constants.dart';
import '../../domain/entities/settings_entity.dart';

class DownloadOptions extends StatefulWidget {
  const DownloadOptions({
    super.key,
    required this.settings,
    required this.originalLanguage,
  });
  final SettingsEntity settings;
  final String? originalLanguage;
  @override
  State<DownloadOptions> createState() => _DownloadOptionsState();
}

class _DownloadOptionsState extends State<DownloadOptions> {
  bool translated = false;
  late String language = widget.settings.translationTargetLanguage;

  Widget _resize(Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      alignment: Alignment.topCenter,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = widget.settings.translationProvider;
    final choices = TranslationConstants.languages;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Download for offline reading',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.menu_book_outlined),
                  label: Text('Original'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.translate),
                  label: Text('Translated'),
                ),
              ],
              selected: {translated},
              onSelectionChanged: (v) => setState(() => translated = v.single),
            ),
            const SizedBox(height: 16),
            _resize(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (translated) ...[
                    DropdownButtonFormField<String>(
                      initialValue: language,
                      isExpanded: true,
                      menuMaxHeight: 360,
                      decoration: const InputDecoration(
                        labelText: 'Translation language',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        if (!choices.any((l) => l.code == language))
                          DropdownMenuItem(
                            value: language,
                            child: Text(language),
                          ),
                        for (final l in choices)
                          DropdownMenuItem(
                            value: l.code,
                            child: Text(
                              l.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => language = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Chapter text will be sent to ${provider.label}. Both the original and translation will be available offline. Provider limits may apply.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ] else
                    Text(
                      'Save all chapters in the original language${widget.originalLanguage == null ? '' : ' (${widget.originalLanguage})'}.',
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.download_outlined),
              label: Text(
                translated
                    ? 'Download · ${TranslationConstants.shortLabelOf(language)}'
                    : 'Download original',
              ),
              onPressed: () =>
                  Navigator.pop(context, translated ? language : ''),
            ),
          ],
        ),
      ),
    );
  }
}
