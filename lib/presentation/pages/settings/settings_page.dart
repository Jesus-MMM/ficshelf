import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../providers/database_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/history_provider.dart';
import '../../providers/search_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/work_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/skeletons.dart';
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
          : _SettingsBody(settings: settingsAsync.valueOrNull ?? const SettingsEntity()),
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

    void update(SettingsEntity Function(SettingsEntity) change) =>
        notifier.updateSettings(change(settings));

    return ListView(
      padding: const EdgeInsets.all(UiConstants.pagePadding),
      children: [
        const SectionHeader(
          title: 'Appearance',
          subtitle: 'How the app looks outside the reader',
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
              subtitle: const Text('Pure black surfaces to save battery'),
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
              title: const Text('Keep screen on'),
              subtitle: const Text('Prevents the display from sleeping while reading'),
              value: settings.readerKeepScreenOn,
              onChanged: (v) => update((s) => s.copyWith(readerKeepScreenOn: v)),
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
              subtitle: const Text('Download chapters when a work is bookmarked'),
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
              subtitle: const Text('Keeps recent searches to repeat them faster'),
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
              onChanged: (v) => update((s) => s.copyWith(smartRecommendations: v)),
            ),
            _TileDivider(),
            ListTile(
              leading: Icon(Icons.cleaning_services_outlined, color: AppColors.error),
              title: const Text('Clear cached content'),
              subtitle: Text('Chapter and work cache · limit ${settings.cacheSizeLimit} MB'),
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
              onChanged: (v) => update((s) => s.copyWith(notificationsEnabled: v)),
            ),
            if (settings.notificationsEnabled) ...[
              _TileDivider(),
              SwitchListTile(
                title: const Text('Bookmark updates'),
                subtitle: const Text('When a bookmarked work gets a new chapter'),
                value: settings.notifyBookmarks,
                onChanged: (v) => update((s) => s.copyWith(notifyBookmarks: v)),
              ),
              _TileDivider(),
              SwitchListTile(
                title: const Text('Subscription updates'),
                value: settings.notifySubscriptions,
                onChanged: (v) => update((s) => s.copyWith(notifySubscriptions: v)),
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
                onChanged: (v) => update((s) => s.copyWith(ttsSpeed: v)),
              ),
              _TileDivider(),
              _SliderTile(
                title: 'Pitch',
                valueLabel: settings.ttsPitch.toStringAsFixed(1),
                value: settings.ttsPitch,
                min: 0.5,
                max: 2.0,
                divisions: 15,
                onChanged: (v) => update((s) => s.copyWith(ttsPitch: v)),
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

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Clear cached content?',
      message: 'Cached works and chapters will be downloaded again when needed. '
          'Your library, history and downloads are kept.',
      confirmLabel: 'Clear cache',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(databaseProvider).clearCache();
    if (!context.mounted) return;

    ref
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
      message: 'Every preference returns to its default value. Your library, history and '
          'downloads are not affected.',
      confirmLabel: 'Reset',
    );
    if (!confirmed || !context.mounted) return;

    await ref.read(settingsProvider.notifier).resetSettings();
    if (!context.mounted) return;

    // El tema vive además en el provider, para que no dependa de una lectura
    // asíncrona de Hive: se sincroniza con el valor por defecto.
    final defaults = ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    ref.read(themeModeProvider.notifier).setThemeMode(defaults.themeMode);
    context.showSnackBar('Settings reset');
  }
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
    return const Divider(height: 1, indent: UiConstants.cardPadding, endIndent: UiConstants.cardPadding);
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
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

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
              Expanded(child: Text(title, style: context.theme.textTheme.titleSmall)),
              Text(
                valueLabel,
                style: context.theme.textTheme.labelMedium
                    ?.copyWith(color: context.colorScheme.onSurfaceVariant),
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
          ),
        ],
      ),
    );
  }
}
