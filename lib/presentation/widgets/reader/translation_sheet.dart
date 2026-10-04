import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/translation_constants.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../../domain/entities/translation_entity.dart';
import '../../providers/settings_provider.dart';
import '../../providers/translation_provider.dart';
import '../common/app_sheet.dart';
import 'language_picker_sheet.dart';

/// Ajustes de traducción del capítulo que se está leyendo.
///
/// El proveedor se elige en Ajustes (es una preferencia de la cuenta, no del
/// capítulo) y aquí se elige el idioma de origen y el destino, que es lo que
/// cambia cada obra. Todo se escribe en los ajustes persistidos, sin botón de
/// guardar: cualquier cambio se ve al instante en el capítulo abierto.
class TranslationSheet extends ConsumerWidget {
  const TranslationSheet({
    super.key,
    required this.workId,
    required this.chapterNumber,
    required this.chapterHtml,
  });

  final int workId;
  final int chapterNumber;
  final String? chapterHtml;

  static Future<void> show(
    BuildContext context, {
    required int workId,
    required int chapterNumber,
    required String? chapterHtml,
  }) {
    return AppSheet.show<void>(
      context: context,
      child: TranslationSheet(
        workId: workId,
        chapterNumber: chapterNumber,
        chapterHtml: chapterHtml,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).valueOrNull;
    if (settings == null) {
      return const Padding(
        padding: EdgeInsets.all(UiConstants.spaceXl),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final notifier = ref.read(settingsProvider.notifier);
    final translation = ref.watch(chapterTranslationProvider(workId));
    final apiKey = ref.watch(translationApiKeyProvider);
    final provider = settings.translationProvider;
    final isTranslating = translation.isTranslating(chapterNumber);
    final done = translation.translationFor(chapterNumber);
    final needsKey = provider.requiresApiKey &&
        apiKey.hasValue &&
        (apiKey.value ?? '').trim().isEmpty;

    void update(SettingsEntity Function(SettingsEntity) change) =>
        notifier.updateSettings(change(settings));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeader(
          title: 'Translation',
          subtitle: 'Machine translation of the chapter you are reading',
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              UiConstants.spaceXl,
              0,
              UiConstants.spaceXl,
              UiConstants.spaceLg,
            ),
            children: [
              _LanguageRow(
                label: 'Chapter language',
                value: provider.supportsAutoDetect
                    ? TranslationConstants.labelOf(settings.translationSourceLanguage)
                    : TranslationConstants.shortLabelOf(settings.translationSourceLanguage),
                onTap: () => _pickLanguage(
                  context,
                  selected: settings.translationSourceLanguage,
                  // MyMemory y DeepL necesitan un idioma concreto: ofrecerles
                  // "Detectado" sería una opción que siempre falla.
                  allowAutoDetect: provider.supportsAutoDetect,
                  onSelect: (code) =>
                      update((s) => s.copyWith(translationSourceLanguage: code)),
                ),
              ),
              _LanguageRow(
                label: 'Translate into',
                value: TranslationConstants.labelOf(settings.translationTargetLanguage),
                onTap: () => _pickLanguage(
                  context,
                  selected: settings.translationTargetLanguage,
                  onSelect: (code) =>
                      update((s) => s.copyWith(translationTargetLanguage: code)),
                ),
              ),
              if (!provider.supportsAutoDetect &&
                  settings.translationSourceLanguage == kAutoLanguage) ...[
                const SizedBox(height: UiConstants.spaceSm),
                _Notice(
                  text: '${provider.label} cannot guess the language of the '
                      'chapter. Choose the language it is written in.',
                  isError: true,
                ),
              ],
              const SizedBox(height: UiConstants.spaceSm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.translate_rounded),
                title: const Text('Provider'),
                subtitle: Text('${provider.label} · change it in Settings'),
                trailing: const Icon(Icons.open_in_new_rounded, size: UiConstants.smallIconSize),
                onTap: () {
                  Navigator.of(context).maybePop();
                  context.push('/settings');
                },
              ),
              if (needsKey) ...[
                const SizedBox(height: UiConstants.spaceSm),
                _Notice(
                  text: '${provider.label} needs an API key to answer.',
                  isError: true,
                  actionLabel: 'Settings',
                  onAction: () {
                    Navigator.of(context).maybePop();
                    context.push('/settings');
                  },
                ),
              ],
              const Divider(height: UiConstants.sectionPadding),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.translationAutoTranslate,
                title: const Text('Translate automatically'),
                subtitle: const Text('Every chapter is translated as you open it'),
                onChanged: (value) async {
                  update((s) => s.copyWith(translationAutoTranslate: value));
                  if (value) {
                    await ref
                        .read(chapterTranslationProvider(workId).notifier)
                        .sync(
                          chapterNumber: chapterNumber,
                          html: chapterHtml,
                          enabled: true,
                        );
                  }
                },
              ),
              if (translation.errorChapter == chapterNumber && translation.error != null) ...[
                const SizedBox(height: UiConstants.spaceSm),
                _Notice(
                  text: translation.error!,
                  isError: true,
                  actionLabel: 'Retry',
                  onAction: () => ref
                      .read(chapterTranslationProvider(workId).notifier)
                      .retranslate(
                        chapterNumber: chapterNumber,
                        html: chapterHtml,
                      ),
                ),
              ],
              if (done != null && done.isAlreadyInTarget) ...[
                const SizedBox(height: UiConstants.spaceSm),
                _Notice(
                  text: 'This chapter is already written in '
                      '${TranslationConstants.shortLabelOf(done.targetLanguage)}.',
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            UiConstants.spaceXl,
            0,
            UiConstants.spaceXl,
            UiConstants.spaceXl,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isTranslating
                  ? null
                  : () => ref
                      .read(chapterTranslationProvider(workId).notifier)
                      .translateNow(
                        chapterNumber: chapterNumber,
                        html: chapterHtml,
                      ),
              icon: isTranslating
                  ? const SizedBox(
                      width: UiConstants.smallIconSize,
                      height: UiConstants.smallIconSize,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded),
              label: Text(isTranslating ? 'Translating…' : 'Translate this chapter'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(UiConstants.minTapTarget),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickLanguage(
    BuildContext context, {
    required String selected,
    required ValueChanged<String> onSelect,
    bool allowAutoDetect = false,
  }) {
    return LanguagePickerSheet.show(
      context,
      selected: selected,
      onSelect: onSelect,
      allowAutoDetect: allowAutoDetect,
    );
  }
}

/// Fila que abre el selector de idioma, mostrando el valor a la derecha.
class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: context.textTheme.bodyLarge),
      subtitle: Text(value, style: context.textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

/// Aviso informativo o de error, con reintento opcional.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    this.isError = false,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : context.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(UiConstants.spaceMd),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: UiConstants.smallIconSize,
            color: color,
          ),
          const SizedBox(width: UiConstants.spaceSm),
          Expanded(
            child: Text(
              text,
              style: context.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel ?? 'Retry'),
            ),
        ],
      ),
    );
  }
}
