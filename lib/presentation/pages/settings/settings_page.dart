import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../providers/database_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final settings = settingsAsync.valueOrNull ?? const SettingsEntity();
    // final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader('Appearance'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Toggle dark/light theme'),
                  value: ref.watch(themeModeProvider) == ThemeMode.dark,
                  onChanged: (_) => ref.read(themeModeProvider.notifier).toggleTheme(),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('AMOLED Dark'),
                  subtitle: const Text('Pure black background'),
                  value: settings.useAmoledDark,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(useAmoledDark: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('Sepia Mode'),
                  subtitle: const Text('Warm paper-like background'),
                  value: settings.useSepiaMode,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(useSepiaMode: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Reader'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Font Size'),
                  subtitle: Slider(
                    value: settings.readerFontSize,
                    min: UiConstants.readerMinFontSize,
                    max: UiConstants.readerMaxFontSize,
                    divisions: 20,
                    label: '${settings.readerFontSize.round()}',
                    onChanged: (v) => ref.read(settingsProvider.notifier).updateReaderFontSize(v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: const Text('Line Height'),
                  subtitle: Slider(
                    value: settings.readerLineHeight,
                    min: 1.0,
                    max: 2.5,
                    divisions: 15,
                    label: settings.readerLineHeight.toStringAsFixed(1),
                    onChanged: (v) => ref.read(settingsProvider.notifier).updateReaderLineHeight(v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('Keep Screen On'),
                  value: settings.readerKeepScreenOn,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(readerKeepScreenOn: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Downloads'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Auto-Download'),
                  subtitle: const Text('Download works when bookmarked'),
                  value: settings.autoDownload,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(autoDownload: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('WiFi Only'),
                  subtitle: const Text('Only download on WiFi'),
                  value: settings.wifiOnlyDownload,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(wifiOnlyDownload: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Cache & Storage'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Cache Size Limit'),
                  subtitle: Text('${settings.cacheSizeLimit} MB'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      ref.read(databaseProvider).clearCache();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cache cleared')),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Data'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Save Search History'),
                  value: settings.saveSearchHistory,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(saveSearchHistory: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('Smart Recommendations'),
                  value: settings.smartRecommendations,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(smartRecommendations: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Notifications'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable Notifications'),
                  value: settings.notificationsEnabled,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(notificationsEnabled: v),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  title: const Text('Bookmark Updates'),
                  value: settings.notifyBookmarks,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(notifyBookmarks: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader('Text-to-Speech'),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable TTS'),
                  subtitle: const Text('Listen to works aloud'),
                  value: settings.ttsEnabled,
                  onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                    settings.copyWith(ttsEnabled: v),
                  ),
                ),
                if (settings.ttsEnabled) ...[
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    title: const Text('Speech Speed'),
                    subtitle: Slider(
                      value: settings.ttsSpeed,
                      min: 0.25,
                      max: 2.0,
                      divisions: 7,
                      label: settings.ttsSpeed.toStringAsFixed(2),
                      onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
                        settings.copyWith(ttsSpeed: v),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 32),
          Center(
            child: TextButton(
              onPressed: () {
                ref.read(settingsProvider.notifier).resetSettings();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Settings reset to default')),
                );
              },
              child: const Text('Reset All Settings'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
