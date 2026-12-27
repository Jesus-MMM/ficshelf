import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/translation_constants.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../../domain/entities/translation_entity.dart';
import '../../providers/database_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/history_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/translation_provider.dart';
import '../../providers/work_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/skeletons.dart';
import '../../widgets/reader/language_picker_sheet.dart';
import '../../widgets/reader/reader_settings_sheet.dart';

/// Ajustes de la app.
///
/// Se organiza por dónde affects la decisión (apariencia, lectura, descargas,
/// datos, avisos) en vez de por entidad técnica. Cada opción escribe en
/// `SettingsEntity`, que es la única fuente de verdad: el lector y las hojas de
/// configuración leen de ahí, así que un cambio se ve al instante.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.isLoading && settingsAsync.valueOrNull == null
          ? const RowListSkeleton()
          : _SettingsBody(
              settings: settingsAsync.valueOrNull ?? const SettingsEntity(),
            ),
    );
  }
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody({required this.settings});

  final SettingsEntity settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(settingsProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);

    void update(
      SettingsEntity Function(SettingsEntity) change, {
      bool debounce = false,
    }) => notifier.updateSettings(change(settings), debounceSave: debounce);

    return ListView(
      padding: const EdgeInsets.all(UiConstants.pagePadding),
      children: [
        const SectionHeader(
          title: 'Appearance',
          subtitle: 'Choose a theme for the app',
        ),
        _SettingsGroup(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                UiConstants.cardPadding,
                UiConstants.cardPadding,
                UiConstants.cardPadding,
                UiConstants.spaceMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Theme', style: context.theme.textTheme.titleSmall),
                  const SizedBox(height: UiConstants.spaceSm),
                  SegmentedButton<ThemeMode>(
                    expandedInsets: EdgeInsets.zero,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                        icon: Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                        icon: Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                        icon: Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: {themeMode},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(selection.first),
                  ),
                ],
              ),
            ),
            _TileDivider(),
            SwitchListTile(
              title: const Text('AMOLED dark'),
              subtitle: const Text('Use black paper in the reader'),
              value: settings.useAmoledDark,
              onChanged: (v) => update((s) => s.copyWith(useAmoledDark: v)),
            ),
            _TileDivider(),
            SwitchListTile(
              title: const Text('Sepia'),
              subtitle: const Text('Warm paper background in the reader'),
              value: settings.useSepiaMode,
              onChanged: (v) => update((s) => s.copyWith(useSepiaMode: v)),
            ),
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(
          title: 'Reading',
          subtitle: 'Typography, margins and gestures of the reader',
        ),
        _SettingsGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.chrome_reader_mode_outlined),
              title: const Text('Reader preferences'),
              subtitle: Text(
                '${settings.readerFontSize.round()} pt · ${settings.readerFontFamily ?? 'System font'}'
                ' · line ${settings.readerLineHeight.toStringAsFixed(1)}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => ReaderSettingsSheet.show(context),
            ),
            _TileDivider(),
            SwitchListTile(
              title: const Text('Continuous reading'),
              subtitle: const Text(
                'Open the next chapter when you reach the end',
              ),
              value: settings.continuousReading,
              onChanged: (v) => update((s) => s.copyWith(continuousReading: v)),
            ),
            SwitchListTile(
              title: const Text('Auto-scroll'),
              value: settings.readerAutoScroll,
              onChanged: (v) => update((s) => s.copyWith(readerAutoScroll: v)),
            ),
            if (settings.readerAutoScroll)
              _SliderTile(
                title: 'Scroll speed',
                valueLabel:
                    '${(settings.readerAutoScrollSpeed * 60).round()} px/s',
                value: settings.readerAutoScrollSpeed,
                min: 0.1,
                max: 1,
                divisions: 9,
                onChanged: (v) => update(
                  (s) => s.copyWith(readerAutoScrollSpeed: v),
                  debounce: true,
                ),
                onChangeEnd: (_) => notifier.flushPendingSave(),
              ),
            _SliderTile(
              title: 'Preload chapters',
              valueLabel: '${settings.prefetchCount}',
              value: settings.prefetchCount.toDouble(),
              min: 0,
              max: 3,
              divisions: 3,
              onChanged: (v) => update(
                (s) => s.copyWith(prefetchCount: v.round()),
                debounce: true,
              ),
              onChangeEnd: (_) => notifier.flushPendingSave(),
            ),
            SwitchListTile(
              title: const Text('Keep screen on'),
              subtitle: const Text(
                'Prevents the display from sleeping while reading',
              ),
              value: settings.readerKeepScreenOn,
              onChanged: (v) =>
                  update((s) => s.copyWith(readerKeepScreenOn: v)),
            ),
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(
          title: 'Downloads',
          subtitle: 'What is stored on the device for offline reading',
        ),
        _SettingsGroup(
          children: [
            SwitchListTile(
              title: const Text('Auto-download'),
              subtitle: const Text('Save works when added to local favorites'),
              value: settings.autoDownload,
              onChanged: (v) => update((s) => s.copyWith(autoDownload: v)),
            ),
            _TileDivider(),
            SwitchListTile(
              title: const Text('Wi-Fi only'),
              subtitle: const Text('Never download over mobile data'),
              value: settings.wifiOnlyDownload,
              onChanged: (v) => update((s) => s.copyWith(wifiOnlyDownload: v)),
            ),
            _TileDivider(),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Downloaded works'),
              subtitle: const Text('Manage offline chapters'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/downloads'),
            ),
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(title: 'Data'),
        _SettingsGroup(
          children: [
            SwitchListTile(
              title: const Text('Save search history'),
              subtitle: const Text(
                'Keeps recent searches to repeat them faster',
              ),
              value: settings.saveSearchHistory,
              onChanged: (v) {
                update((s) => s.copyWith(saveSearchHistory: v));
                if (!v) _clearSearchHistory(context, ref);
              },
            ),
            _TileDivider(),
            SwitchListTile(
              title: const Text('Smart recommendations'),
              subtitle: const Text('Uses your library to suggest works'),
              value: settings.smartRecommendations,
              onChanged: (v) =>
                  update((s) => s.copyWith(smartRecommendations: v)),
            ),
            _TileDivider(),
            ListTile(
              leading: Icon(
                Icons.cleaning_services_outlined,
                color: AppColors.error,
              ),
              title: const Text('Clear cached content'),
              subtitle: Text(
                'Chapter and work cache · limit ${settings.cacheSizeLimit} MB',
              ),
              onTap: () => _clearCache(context, ref),
            ),
            _TileDivider(),
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Account and data'),
              subtitle: const Text('Sign in, sign out and local data'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/profile'),
            ),
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(title: 'Notifications'),
        _SettingsGroup(
          children: [
            SwitchListTile(
              title: const Text('Enable notifications'),
              value: settings.notificationsEnabled,
              onChanged: (v) =>
                  update((s) => s.copyWith(notificationsEnabled: v)),
            ),
            if (settings.notificationsEnabled) ...[
              _TileDivider(),
              SwitchListTile(
                title: const Text('Favorite updates'),
                subtitle: const Text(
                  'Check local favorites on library refresh',
                ),
                value: settings.notifyBookmarks,
                onChanged: (v) => update((s) => s.copyWith(notifyBookmarks: v)),
              ),
            ],
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(title: 'Text to speech'),
        _SettingsGroup(
          children: [
            SwitchListTile(
              title: const Text('Read aloud'),
              subtitle: const Text('Narrate the chapter you are reading'),
              value: settings.ttsEnabled,
              onChanged: (v) => update((s) => s.copyWith(ttsEnabled: v)),
            ),
            if (settings.ttsEnabled) ...[
              _TileDivider(),
              _SliderTile(
                title: 'Speed',
                valueLabel: '${settings.ttsSpeed.toStringAsFixed(2)}×',
                value: settings.ttsSpeed,
                min: 0.25,
                max: 2.0,
                divisions: 7,
                onChanged: (v) =>
                    update((s) => s.copyWith(ttsSpeed: v), debounce: true),
                onChangeEnd: (_) => notifier.flushPendingSave(),
              ),
              _TileDivider(),
              _SliderTile(
                title: 'Pitch',
                valueLabel: settings.ttsPitch.toStringAsFixed(1),
                value: settings.ttsPitch,
                min: 0.5,
                max: 2.0,
                divisions: 15,
                onChanged: (v) =>
                    update((s) => s.copyWith(ttsPitch: v), debounce: true),
                onChangeEnd: (_) => notifier.flushPendingSave(),
              ),
            ],
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        const SectionHeader(
          title: 'Translation',
          subtitle: 'Machine translation with an external provider',
        ),
        _SettingsGroup(
          children: [
            SwitchListTile(
              title: const Text('Translate automatically'),
              subtitle: const Text('Each chapter is translated as you open it'),
              value: settings.translationAutoTranslate,
              onChanged: (v) =>
                  update((s) => s.copyWith(translationAutoTranslate: v)),
            ),
            _TileDivider(),
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: const Text('Provider'),
              subtitle: Text(settings.translationProvider.label),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _pickProvider(context, ref),
            ),
            _TileDivider(),
            ListTile(
              leading: const Icon(Icons.language_rounded),
              title: const Text('Default target language'),
              subtitle: Text(
                TranslationConstants.labelOf(
                  settings.translationTargetLanguage,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _pickTargetLanguage(context, ref),
            ),
            if (_needsCredentials(settings)) ...[
              _TileDivider(),
              _ApiKeyTile(provider: settings.translationProvider),
            ],
            if (settings.translationProvider ==
                TranslationProvider.libreTranslate) ...[
              _TileDivider(),
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('LibreTranslate server'),
                subtitle: Text(settings.translationLibreEndpoint),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _editLibreEndpoint(context, ref),
              ),
            ],
            if (settings.translationProvider == TranslationProvider.deepl) ...[
              _TileDivider(),
              SwitchListTile(
                title: const Text('Free plan'),
                subtitle: const Text(
                  'Use the free DeepL endpoint with its monthly limit',
                ),
                value: settings.translationDeeplFreeTier,
                onChanged: (v) =>
                    update((s) => s.copyWith(translationDeeplFreeTier: v)),
              ),
            ],
          ],
        ),
        const SizedBox(height: UiConstants.spaceXl),
        OutlinedButton.icon(
          icon: const Icon(Icons.restart_alt_rounded),
          label: const Text('Reset all settings'),
          onPressed: () => _resetSettings(context, ref),
        ),
        const SizedBox(height: UiConstants.pagePadding),
      ],
    );
  }

  /// Si el proveedor seleccionado acepta credenciales.
  ///
  /// MyMemory queda fuera a propósito: no acepta clave y ofrecerla sería pedir
  /// algo que no existe. En LibreTranslate es opcional, porque depende del
  /// servidor configurado.
  bool _needsCredentials(SettingsEntity settings) =>
      settings.translationProvider.usesApiKey;

  Future<void> _pickProvider(BuildContext context, WidgetRef ref) async {
    final settings =
        ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    final selected = await AppSheet.show<TranslationProvider>(
      context: context,
      child: _ProviderPickerSheet(selected: settings.translationProvider),
    );
    if (selected == null || !context.mounted) return;
    ref
        .read(settingsProvider.notifier)
        .updateSettings(settings.copyWith(translationProvider: selected));
  }

  Future<void> _pickTargetLanguage(BuildContext context, WidgetRef ref) async {
    final settings =
        ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    await LanguagePickerSheet.show(
      context,
      selected: settings.translationTargetLanguage,
      onSelect: (code) => ref
          .read(settingsProvider.notifier)
          .updateSettings(settings.copyWith(translationTargetLanguage: code)),
    );
  }

  Future<void> _editLibreEndpoint(BuildContext context, WidgetRef ref) async {
    final settings =
        ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    final notifier = ref.read(settingsProvider.notifier);
    final endpoint = await promptForText(
      context,
      title: 'LibreTranslate server',
      subtitle: 'Any compatible server, self-hosted or public',
      initial: settings.translationLibreEndpoint,
      hint: TranslationConfig.defaultLibreEndpoint,
      keyboardType: TextInputType.url,
    );
    if (endpoint == null || !context.mounted) return;
    final trimmed = endpoint.trim();
    notifier.updateSettings(
      settings.copyWith(
        translationLibreEndpoint: trimmed.isEmpty
            ? TranslationConfig.defaultLibreEndpoint
            : trimmed,
      ),
    );
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Clear cached content?',
      message:
          'Cached works and chapters will be downloaded again when needed. '
          'Your library, history and downloads are kept.',
      confirmLabel: 'Clear cache',
    );
    if (!confirmed || !context.mounted) return;

    ref.read(translationRepositoryProvider).clearCache();
    await ref.read(databaseProvider).clearCache();
    if (!context.mounted) return;

    ref
      ..invalidate(chapterTranslationProvider)
      ..invalidate(downloadsProvider)
      ..invalidate(workDetailsProvider)
      ..invalidate(readingHistoryProvider);
    context.showSnackBar('Cache cleared');
  }

  /// Al desactivar el historial se borra lo ya guardado: mantenerlo oculto
  /// sería engañoso.
  Future<void> _clearSearchHistory(BuildContext context, WidgetRef ref) async {
    await ref.read(searchRepositoryProvider).clearSearchHistory();
    if (!context.mounted) return;

    ref.invalidate(searchHistoryProvider);
    context.showSnackBar('Search history cleared');
  }

  Future<void> _resetSettings(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Reset all settings?',
      message:
          'Every preference returns to its default value. Your library, history and '
          'downloads are not affected.',
      confirmLabel: 'Reset',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(settingsProvider.notifier).resetSettings();
    if (!context.mounted) return;

    // El tema vive además en el provider, para que no dependa de una lectura
    // asíncrona de Hive: se sincroniza con el valor por defecto.
    final defaults =
        ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    ref.read(themeModeProvider.notifier).setThemeMode(defaults.themeMode);

    // Las traducciones en memoria se quedan con la clave y el proveedor
    // anteriores, así que también se descartan al reiniciar los ajustes.
    ref.read(translationRepositoryProvider).clearCache();
    ref.invalidate(translationApiKeyProvider);
    ref.invalidate(chapterTranslationProvider);
    context.showSnackBar('Settings reset');
  }
}

/// Selector del proveedor de traducción.
///
/// Cada opción explica en una línea qué tiene de bueno y de malo, porque la
/// diferencia entre "sin clave" y "con clave" y un límite diario son justo los
/// datos que hacen falta para elegir y no se pueden intuir por el nombre.
class _ProviderPickerSheet extends StatelessWidget {
  const _ProviderPickerSheet({required this.selected});

  final TranslationProvider selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SheetHeader(
          title: 'Translation provider',
          subtitle: 'Who translates your chapters',
        ),
        Flexible(
          child: RadioGroup<TranslationProvider>(
            groupValue: selected,
            onChanged: (value) {
              if (value != null) Navigator.of(context).pop(value);
            },
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                UiConstants.spaceXl,
                0,
                UiConstants.spaceXl,
                UiConstants.spaceLg,
              ),
              children: [
                for (final provider in TranslationProvider.values) ...[
                  RadioListTile<TranslationProvider>(
                    value: provider,
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: [
                        Flexible(child: Text(provider.label)),
                        const SizedBox(width: UiConstants.spaceSm),
                        if (provider.requiresApiKey)
                          const _ProviderBadge(
                            label: 'API key',
                            isWarning: true,
                          )
                        else if (provider.usesApiKey)
                          const _ProviderBadge(label: 'Key optional')
                        else
                          const _ProviderBadge(label: 'No key needed'),
                      ],
                    ),
                    subtitle: Text(provider.notes),
                  ),
                  if (provider != TranslationProvider.values.last)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Distintivo pequeño de la opción elegida en el selector de proveedor.
class _ProviderBadge extends StatelessWidget {
  const _ProviderBadge({required this.label, this.isWarning = false});

  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final color = isWarning ? AppColors.warning : context.palette.success;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: UiConstants.spaceSm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(UiConstants.chipBorderRadius),
      ),
      child: Text(
        label,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Fila de la API key del proveedor.
///
/// La clave no está en los ajustes sino en el almacenamiento seguro, así que su
/// estado se lee aquí en vez de en el cuerpo de la pantalla, y se invalida el
/// notificador de traducción al cambiar: la clave se cachea para no consultar el
/// almacén seguro en cada capítulo.
class _ApiKeyTile extends ConsumerStatefulWidget {
  const _ApiKeyTile({required this.provider});

  final TranslationProvider provider;

  @override
  ConsumerState<_ApiKeyTile> createState() => _ApiKeyTileState();
}

class _ApiKeyTileState extends ConsumerState<_ApiKeyTile> {
  String? _key;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await ref
        .read(secureStorageDataSourceProvider)
        .getString(TranslationConstants.apiKeyStorageKey);
    if (!mounted) return;
    setState(() => _key = key);
  }

  Future<void> _edit() async {
    final entered = await promptForText(
      context,
      title: '${widget.provider.label} API key',
      subtitle: 'Stored only on this device. Leave it empty to remove it.',
      initial: _key ?? '',
      hint: 'Paste your key',
      obscure: true,
    );
    if (entered == null || !mounted) return;

    final trimmed = entered.trim();
    final storage = ref.read(secureStorageDataSourceProvider);
    if (trimmed.isEmpty) {
      await storage.removeString(TranslationConstants.apiKeyStorageKey);
    } else {
      await storage.saveString(TranslationConstants.apiKeyStorageKey, trimmed);
    }
    if (!mounted) return;

    // La clave se cachea en el notificador y las traducciones ya hechas se
    // guardan por proveedor: sin esto, cambiar la clave no se notaría hasta
    // reentrar en el lector.
    ref.read(translationRepositoryProvider).clearCache();
    ref.invalidate(translationApiKeyProvider);
    ref.invalidate(chapterTranslationProvider);
    setState(() => _key = trimmed.isEmpty ? null : trimmed);
    context.showSnackBar(trimmed.isEmpty ? 'API key removed' : 'API key saved');
  }

  @override
  Widget build(BuildContext context) {
    final hasKey = _key != null && _key!.isNotEmpty;
    return ListTile(
      leading: const Icon(Icons.key_rounded),
      title: Text('${widget.provider.label} API key'),
      subtitle: Text(
        hasKey
            ? 'Saved in the secure storage of this device'
            : widget.provider.requiresApiKey
            ? 'Required by this provider'
            : 'Optional, and only some servers ask for it',
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: _edit,
    );
  }
}

/// Pide un valor de texto en un diálogo.
///
/// Devuelve `null` si se cancela; un texto vacío es una respuesta válida (en el
/// caso de la clave, quitarla).
Future<String?> promptForText(
  BuildContext context, {
  required String title,
  String? subtitle,
  String initial = '',
  String? hint,
  bool obscure = false,
  TextInputType? keyboardType,
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            autofocus: true,
            obscureText: obscure,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: keyboardType,
            decoration: InputDecoration(hintText: hint),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: UiConstants.spaceMd),
            Text(
              subtitle,
              style: dialogContext.theme.textTheme.bodySmall?.copyWith(
                color: dialogContext.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

/// Tarjeta con separadores internos coherentes.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(children: children),
    );
  }
}

class _TileDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      indent: UiConstants.cardPadding,
      endIndent: UiConstants.cardPadding,
    );
  }
}

/// Control deslizante con su valor a la vista, para no depender de la etiqueta
/// flotante.
class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onChangeEnd,
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        UiConstants.cardPadding,
        UiConstants.spaceMd,
        UiConstants.cardPadding,
        UiConstants.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: context.theme.textTheme.titleSmall),
              ),
              Text(
                valueLabel,
                style: context.theme.textTheme.labelMedium?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: valueLabel,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ],
      ),
    );
  }
}
