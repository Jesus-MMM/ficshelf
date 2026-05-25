import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/theme/colors.dart';
import '../../../domain/entities/settings_entity.dart';
import '../../providers/settings_provider.dart';

class ReaderSettingsPanel extends ConsumerWidget {
  const ReaderSettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final settings = settingsAsync.valueOrNull ?? const SettingsEntity();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Reader Settings', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          _SettingSlider(
            label: 'Font Size',
            value: settings.readerFontSize,
            min: UiConstants.readerMinFontSize,
            max: UiConstants.readerMaxFontSize,
            displayValue: '${settings.readerFontSize.round()}',
            onChanged: (v) => ref.read(settingsProvider.notifier).updateReaderFontSize(v),
          ),
          const SizedBox(height: 16),
          _SettingSlider(
            label: 'Line Height',
            value: settings.readerLineHeight,
            min: 1.0,
            max: 2.5,
            displayValue: settings.readerLineHeight.toStringAsFixed(1),
            onChanged: (v) => ref.read(settingsProvider.notifier).updateReaderLineHeight(v),
          ),
          const SizedBox(height: 16),
          _SettingSlider(
            label: 'Margin',
            value: settings.readerMargin,
            min: 8,
            max: 32,
            displayValue: '${settings.readerMargin.round()}px',
            onChanged: (v) => ref.read(settingsProvider.notifier).updateSettings(
              settings.copyWith(readerMargin: v),
            ),
          ),
          const SizedBox(height: 20),
          Text('Background', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _BgOption(
                color: Colors.white,
                label: 'White',
                selected: !settings.useAmoledDark && !settings.useSepiaMode,
                onTap: () => ref.read(settingsProvider.notifier).updateSettings(
                  settings.copyWith(useAmoledDark: false, useSepiaMode: false),
                ),
              ),
              _BgOption(
                color: const Color(0xFFF5E6C8),
                label: 'Sepia',
                selected: settings.useSepiaMode,
                onTap: () => ref.read(settingsProvider.notifier).updateSettings(
                  settings.copyWith(useSepiaMode: true, useAmoledDark: false),
                ),
              ),
              _BgOption(
                color: const Color(0xFF1A1A2E),
                label: 'Dark',
                selected: false,
                onTap: () => ref.read(settingsProvider.notifier).updateSettings(
                  settings.copyWith(useAmoledDark: false, useSepiaMode: false),
                ),
              ),
              _BgOption(
                color: Colors.black,
                label: 'AMOLED',
                selected: settings.useAmoledDark,
                onTap: () => ref.read(settingsProvider.notifier).updateSettings(
                  settings.copyWith(useAmoledDark: true, useSepiaMode: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _SettingSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String displayValue;
  final ValueChanged<double> onChanged;

  const _SettingSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.displayValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 80, child: Text(label)),
        Expanded(
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
        SizedBox(
          width: 48,
          child: Text(displayValue, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _BgOption extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BgOption({required this.color, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
                width: selected ? 2.5 : 1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}
