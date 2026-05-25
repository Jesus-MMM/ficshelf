import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/settings_entity.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../data/repositories/settings_repository_impl.dart';
import 'database_provider.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.read(databaseProvider);
  return SettingsRepositoryImpl(database: db);
});

final settingsProvider = StateNotifierProvider<SettingsNotifier, AsyncValue<SettingsEntity>>((ref) {
  return SettingsNotifier(ref.read(settingsRepositoryProvider));
});

class SettingsNotifier extends StateNotifier<AsyncValue<SettingsEntity>> {
  final SettingsRepository _settingsRepository;

  SettingsNotifier(this._settingsRepository) : super(const AsyncValue.loading()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final result = await _settingsRepository.getSettings();
    state = result.when(
      (settings) => AsyncValue.data(settings),
      (error) => AsyncValue.error(error, StackTrace.current),
    );
  }

  Future<void> updateSettings(SettingsEntity newSettings) async {
    state = AsyncValue.data(newSettings);
    await _settingsRepository.saveSettings(newSettings);
  }

  Future<void> updateReaderFontSize(double size) async {
    state.whenData((settings) {
      updateSettings(settings.copyWith(readerFontSize: size));
    });
  }

  Future<void> updateReaderLineHeight(double height) async {
    state.whenData((settings) {
      updateSettings(settings.copyWith(readerLineHeight: height));
    });
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    state.whenData((settings) {
      updateSettings(settings.copyWith(themeMode: mode));
    });
  }

  Future<void> resetSettings() async {
    await _settingsRepository.resetSettings();
    await _loadSettings();
  }
}
