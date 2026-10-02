import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import 'settings_provider.dart';

/// Modo de tema de la aplicación.
///
/// Se inicializa desde los ajustes persistidos (antes siempre arrancaba en
/// oscuro, ignorando la preferencia guardada) y escribe cualquier cambio en
/// [SettingsEntity.themeMode].
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  return ThemeModeNotifier(ref);
});

/// Brillo del sistema operativo, reactivo.
///
/// Se apoya en [WidgetsBindingObserver] en vez de en el callback global
/// `onPlatformBrightnessChanged`: así el modo "Sistema" se actualiza al cambiar
/// el tema del móvil sin robarle el callback a ninguna otra parte de la app.
class PlatformBrightnessNotifier extends ChangeNotifier
    with WidgetsBindingObserver {
  PlatformBrightnessNotifier() {
    WidgetsBinding.instance.addObserver(this);
    _brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  late Brightness _brightness;

  Brightness get brightness => _brightness;

  @override
  void didChangePlatformBrightness() {
    final next = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    if (next == _brightness) return;
    _brightness = next;
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final platformBrightnessProvider =
    ChangeNotifierProvider<PlatformBrightnessNotifier>(
      (ref) => PlatformBrightnessNotifier(),
    );

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._ref) : super(ThemeMode.dark) {
    _restore();
  }

  final Ref _ref;

  /// Si el usuario ya eligió un modo, la carga tardía de los ajustes no debe
  /// pisar esa elección. Antes se comparaba contra `ThemeMode.dark` (el valor
  /// inicial) y por eso tocar "Oscuro" sin cambios no contaba como elección.
  bool _chosenByUser = false;

  void _restore() {
    // Los ajustes pueden tardar un momento en leerse de Hive: cuando lleguen,
    // se adoptan sin sobreescribir lo que el usuario elija antes.
    final saved = _ref.read(settingsProvider).valueOrNull;
    if (saved != null) {
      state = saved.themeMode;
      return;
    }
    _ref.listen(settingsProvider, (previous, next) {
      if (_chosenByUser) return;
      final themeMode = next.valueOrNull?.themeMode;
      if (themeMode != null) state = themeMode;
    });
  }

  void setThemeMode(ThemeMode mode) {
    _chosenByUser = true;
    if (mode == state) {
      // Aun sin cambio visible, se persiste: si el valor inicial era el
      // Restaurado de Hive, todavía no está escrito.
      _ref.read(settingsProvider.notifier).updateThemeMode(mode);
      return;
    }
    state = mode;
    _ref.read(settingsProvider.notifier).updateThemeMode(mode);
  }

  void toggleTheme() {
    setThemeMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }
}

/// Tema efectivo de la app.
final appThemeProvider = Provider<ThemeData>((ref) {
  final mode = ref.watch(themeModeProvider);
  switch (mode) {
    case ThemeMode.light:
      return AppTheme.lightTheme;
    case ThemeMode.dark:
      return AppTheme.darkTheme;
    case ThemeMode.system:
      final brightness = ref.watch(platformBrightnessProvider).brightness;
      return AppTheme.forBrightness(brightness);
  }
});
