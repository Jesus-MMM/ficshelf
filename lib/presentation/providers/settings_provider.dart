import 'dart:async';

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

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AsyncValue<SettingsEntity>>((ref) {
      return SettingsNotifier(ref.read(settingsRepositoryProvider));
    });

class SettingsNotifier extends StateNotifier<AsyncValue<SettingsEntity>> {
  SettingsNotifier(this._settingsRepository)
    : super(const AsyncValue.loading()) {
    _loadSettings();
  }

  final SettingsRepository _settingsRepository;

  /// Escrituras encoladas en orden: evita que una escritura antigua sobrescriba
  /// un valor más reciente cuando el usuario arrastra un slider.
  Future<void> _writeChain = Future.value();
  Timer? _saveTimer;
  SettingsEntity? _pendingSettings;

  Future<void> _loadSettings() async {
    final result = await _settingsRepository.getSettings();
    if (!mounted) return;
    state = result.when(
      (settings) => AsyncValue.data(settings),
      (error) => AsyncValue.error(error, StackTrace.current),
    );
  }

  /// Actualiza la configuración en memoria de inmediato y persiste los cambios.
  ///
  /// Con [debounceSave] las escrituras a Hive se agrupan (útil para sliders,
  /// que notifican en cada frame del gesto); el estado en memoria sigue siendo
  /// instantáneo para que la vista previa no tenga latencia.
  Future<void> updateSettings(
    SettingsEntity newSettings, {
    bool debounceSave = false,
  }) async {
    state = AsyncValue.data(newSettings);
    if (debounceSave) {
      _pendingSettings = newSettings;
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 250), () {
        unawaited(flushPendingSave());
      });
      return;
    }
    _saveTimer?.cancel();
    _saveTimer = null;
    _pendingSettings = null;
    await _enqueueSave(newSettings);
  }

  /// Escribe de inmediato el último cambio pendiente de un slider.
  Future<void> flushPendingSave() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    final pending = _pendingSettings;
    _pendingSettings = null;
    if (pending == null) return _writeChain;
    await _enqueueSave(pending);
  }

  Future<void> _enqueueSave(SettingsEntity value) {
    final save = _writeChain.then<void>((_) async {
      await _settingsRepository.saveSettings(value);
    });
    _writeChain = save.catchError((Object _, StackTrace _) {});
    return save;
  }

  Future<void> updateReaderFontSize(
    double size, {
    bool debounceSave = false,
  }) async {
    state.whenData((settings) {
      unawaited(
        updateSettings(
          settings.copyWith(readerFontSize: size),
          debounceSave: debounceSave,
        ),
      );
    });
  }

  Future<void> updateReaderLineHeight(
    double height, {
    bool debounceSave = false,
  }) async {
    state.whenData((settings) {
      unawaited(
        updateSettings(
          settings.copyWith(readerLineHeight: height),
          debounceSave: debounceSave,
        ),
      );
    });
  }

  Future<void> updateThemeMode(ThemeMode mode) async {
    state.whenData((settings) {
      unawaited(updateSettings(settings.copyWith(themeMode: mode)));
    });
  }

  Future<void> resetSettings() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    _pendingSettings = null;
    await _writeChain;
    await _settingsRepository.resetSettings();
    await _loadSettings();
  }

  @override
  void dispose() {
    unawaited(flushPendingSave());
    super.dispose();
  }
}
