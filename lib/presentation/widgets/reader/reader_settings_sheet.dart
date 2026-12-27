import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/typography.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../providers/settings_provider.dart';
import '../common/app_sheet.dart';

/// Ajuste del papel de lectura entre las preferencias existentes.
///
/// La app guarda el papel con tres banderas ([SettingsEntity.useSepiaMode],
/// [SettingsEntity.useAmoledDark] y el modo del tema), así que elegir un papel
/// desde el lector escribe esas mismas banderas en vez de introducir un campo
/// nuevo en la base de datos.
enum ReaderPaperChoice {
  paper('Paper'),
  sepia('Sepia'),
  night('Night'),
  amoled('AMOLED');

  const ReaderPaperChoice(this.label);

  final String label;

  static ReaderPaperChoice fromSettings(
    SettingsEntity settings,
    Brightness brightness,
  ) {
    if (settings.useAmoledDark) return ReaderPaperChoice.amoled;
    if (settings.useSepiaMode) return ReaderPaperChoice.sepia;
    return brightness == Brightness.dark
        ? ReaderPaperChoice.night
        : ReaderPaperChoice.paper;
  }

  static ReaderPaper paperFor(ReaderPaperChoice choice) => switch (choice) {
    ReaderPaperChoice.paper => AppPalette.light.papers.first,
    ReaderPaperChoice.sepia => AppPalette.light.papers.last,
    ReaderPaperChoice.night => AppPalette.dark.papers.first,
    ReaderPaperChoice.amoled => AppPalette.dark.papers.last,
  };

  /// Traduce la elección a las banderas que ya se persisten.
  SettingsEntity applyTo(SettingsEntity settings) => settings.copyWith(
    useSepiaMode: this == ReaderPaperChoice.sepia,
    useAmoledDark: this == ReaderPaperChoice.amoled,
    themeMode: switch (this) {
      ReaderPaperChoice.paper || ReaderPaperChoice.sepia => ThemeMode.light,
      ReaderPaperChoice.night || ReaderPaperChoice.amoled => ThemeMode.dark,
    },
  );
}

/// Panel de ajustes del lector.
///
/// Escribe directamente en los ajustes persistidos, así que cualquier cambio se
/// ve al instante en el capítulo abierto y se recuerda la próxima vez, sin
/// needing de un botón "Guardar" que se olvidaría el usuario.
class ReaderSettingsSheet extends ConsumerWidget {
  const ReaderSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context: context,
      child: const ReaderSettingsSheet(),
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
    final brightness = Theme.of(context).brightness;
    final selectedPaper = ReaderPaperChoice.fromSettings(settings, brightness);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeader(
          title: 'Reading settings',
          subtitle: 'Saved on this device',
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
              _Label(text: 'Paper'),
              const SizedBox(height: UiConstants.spaceSm),
              LayoutBuilder(
                builder: (context, box) {
                  const gap = UiConstants.spaceSm;
                  final columns =
                      box.maxWidth >=
                          4 * MediaQuery.textScalerOf(context).scale(54) +
                              3 * gap +
                              64
                      ? 4
                      : 2;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final choice in ReaderPaperChoice.values)
                        SizedBox(
                          width: (box.maxWidth - gap * (columns - 1)) / columns,
                          child: _PaperOption(
                            paper: ReaderPaperChoice.paperFor(choice),
                            selected: choice == selectedPaper,
                            onTap: () => notifier.updateSettings(
                              choice.applyTo(settings),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: UiConstants.spaceXl),
              _Label(text: 'Text size'),
              _ValueRow(
                value: '${settings.readerFontSize.round()} pt',
                child: Slider(
                  value: settings.readerFontSize.clamp(
                    UiConstants.readerMinFontSize,
                    UiConstants.readerMaxFontSize,
                  ),
                  min: UiConstants.readerMinFontSize,
                  max: UiConstants.readerMaxFontSize,
                  divisions:
                      (UiConstants.readerMaxFontSize -
                              UiConstants.readerMinFontSize)
                          .round(),
                  onChanged: (value) =>
                      notifier.updateReaderFontSize(value, debounceSave: true),
                  onChangeEnd: (_) => notifier.flushPendingSave(),
                ),
              ),
              _Label(text: 'Line spacing'),
              _ValueRow(
                value: settings.readerLineHeight.toStringAsFixed(1),
                child: Slider(
                  value: settings.readerLineHeight.clamp(
                    UiConstants.readerMinLineHeight,
                    UiConstants.readerMaxLineHeight,
                  ),
                  min: UiConstants.readerMinLineHeight,
                  max: UiConstants.readerMaxLineHeight,
                  divisions: 10,
                  onChanged: (value) => notifier.updateReaderLineHeight(
                    value,
                    debounceSave: true,
                  ),
                  onChangeEnd: (_) => notifier.flushPendingSave(),
                ),
              ),
              _Label(text: 'Page margins'),
              _ValueRow(
                value: '${settings.readerMargin.round()} dp',
                child: Slider(
                  value: settings.readerMargin.clamp(
                    UiConstants.readerMinMargin,
                    UiConstants.readerMaxMargin,
                  ),
                  min: UiConstants.readerMinMargin,
                  max: UiConstants.readerMaxMargin,
                  divisions: 14,
                  onChanged: (value) => notifier.updateSettings(
                    settings.copyWith(readerMargin: value),
                    debounceSave: true,
                  ),
                  onChangeEnd: (_) => notifier.flushPendingSave(),
                ),
              ),
              const SizedBox(height: UiConstants.spaceMd),
              _Label(text: 'Typeface'),
              const SizedBox(height: UiConstants.spaceSm),
              Wrap(
                spacing: UiConstants.spaceSm,
                children: [
                  for (final font in ReaderFonts.options)
                    ChoiceChip(
                      label: Text(font.label),
                      selected:
                          (settings.readerFontFamily ?? ReaderFonts.system) ==
                          font.value,
                      onSelected: (_) => notifier.updateSettings(
                        settings.copyWith(readerFontFamily: font.value),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: UiConstants.spaceXl),
              _SwitchRow(
                title: 'Show time left',
                subtitle: 'Estimated reading time for the chapter',
                value: settings.readerShowTimeRemaining,
                onChanged: (value) => notifier.updateSettings(
                  settings.copyWith(readerShowTimeRemaining: value),
                ),
              ),
              _SwitchRow(
                title: 'Tap edges to change chapter',
                subtitle: 'Swipe-free navigation on the screen borders',
                value: settings.readerTapToScroll,
                onChanged: (value) => notifier.updateSettings(
                  settings.copyWith(readerTapToScroll: value),
                ),
              ),
              _SwitchRow(
                title: 'Immersive mode',
                subtitle: 'Hides the system bars while reading',
                value: settings.readerFullScreen,
                onChanged: (value) => notifier.updateSettings(
                  settings.copyWith(readerFullScreen: value),
                ),
              ),
              _SwitchRow(
                title: 'Keep screen on',
                subtitle: 'Prevents the display from turning off mid-chapter',
                value: settings.readerKeepScreenOn,
                onChanged: (value) => notifier.updateSettings(
                  settings.copyWith(readerKeepScreenOn: value),
                ),
              ),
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
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(UiConstants.minTapTarget),
              ),
              child: const Text('Done'),
            ),
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: UiConstants.spaceXs),
    child: Text(text, style: context.theme.textTheme.titleSmall),
  );
}

/// Slider con su valor a la derecha, para no tener que adivinar el número.
class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.value, required this.child});

  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(value, style: context.theme.textTheme.labelMedium),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: context.theme.textTheme.bodyLarge),
      subtitle: Text(subtitle, style: context.theme.textTheme.bodySmall),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Vista previa del papel: muestra sus propios colores, que es la única forma
/// fiable de elegir un fondo de lectura sin abrir el capítulo.
class _PaperOption extends StatelessWidget {
  const _PaperOption({
    required this.paper,
    required this.selected,
    required this.onTap,
  });

  final ReaderPaper paper;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: '${paper.label} background',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
        child: Container(
          height: 44 + MediaQuery.textScalerOf(context).scale(14),
          padding: const EdgeInsets.all(UiConstants.spaceSm),
          decoration: BoxDecoration(
            color: paper.background,
            borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
            border: Border.all(
              color: selected ? paper.accent : paper.outline,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(height: 4, color: paper.text.withValues(alpha: 0.7)),
              const SizedBox(height: 4),
              Container(
                height: 4,
                width: 40,
                color: paper.text.withValues(alpha: 0.4),
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  paper.label,
                  style: TextStyle(
                    fontSize: 11,
                    color: paper.mutedText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
