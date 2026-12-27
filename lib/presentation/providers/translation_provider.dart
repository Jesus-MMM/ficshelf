import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/translation_constants.dart';
import '../../core/errors/result.dart';
import '../../core/utils/trace.dart';
import '../../data/datasources/remote/translation_remote_datasource.dart';
import '../../data/repositories/translation_repository_impl.dart';
import '../../domain/entities/settings_entity.dart';
import '../../domain/entities/translation_entity.dart';
import '../../domain/repositories/translation_repository.dart';
import 'database_provider.dart';
import 'settings_provider.dart';

final translationRepositoryProvider = Provider<TranslationRepository>((ref) {
  return TranslationRepositoryImpl(
    database: ref.read(databaseProvider),
    remoteDataSource: TranslationRemoteDataSource(),
  );
});

/// Clave del proveedor guardada en el almacenamiento seguro.
///
/// Vive como provider para que la interfaz pueda avisar de que falta sin
/// duplicar la lectura del almacén seguro, que es lenta.
final translationApiKeyProvider = FutureProvider<String?>((ref) {
  return ref
      .read(secureStorageDataSourceProvider)
      .getString(TranslationConstants.apiKeyStorageKey);
});

/// Traducción de los capítulos de una obra.
///
/// Se mantiene separada del `readerProvider` porque tiene otro ritmo: el lector
/// descarga en cuanto puede, esto sólo cuando el usuario pide traducir, y sus
/// estados no deben poder tumbar la lectura.
final chapterTranslationProvider = StateNotifierProvider.autoDispose
    .family<ChapterTranslationNotifier, ChapterTranslationState, int>(
      (ref, workId) => ChapterTranslationNotifier(ref, workId),
    );

class ChapterTranslationState {
  const ChapterTranslationState({
    this.chapters = const {},
    this.config,
    this.translating = const {},
    this.error,
    this.errorChapter,
  });

  /// Traducciones ya listas, por número de capítulo.
  final Map<int, TranslatedChapter> chapters;

  /// Configuración con la que se han hecho. Si cambia, las traducciones
  /// anteriores dejan de servir.
  final TranslationConfig? config;

  /// Capítulos con una traducción en curso.
  final Set<int> translating;

  final String? error;

  /// Capítulo al que pertenece [error], para mostrar el reintento en su sitio.
  final int? errorChapter;

  TranslatedChapter? translationFor(int chapterNumber) =>
      chapters[chapterNumber];

  bool isTranslating(int chapterNumber) => translating.contains(chapterNumber);

  bool get isBusy => translating.isNotEmpty;

  ChapterTranslationState copyWith({
    Map<int, TranslatedChapter>? chapters,
    TranslationConfig? config,
    Set<int>? translating,
    bool clearError = false,
    String? error,
    int? errorChapter,
  }) => ChapterTranslationState(
    chapters: chapters ?? this.chapters,
    config: config ?? this.config,
    translating: translating ?? this.translating,
    error: clearError ? null : (error ?? this.error),
    errorChapter: clearError ? null : (errorChapter ?? this.errorChapter),
  );
}

class ChapterTranslationNotifier
    extends StateNotifier<ChapterTranslationState> {
  ChapterTranslationNotifier(this._ref, this.workId)
    : super(const ChapterTranslationState());

  final Ref _ref;
  final int workId;

  /// Traducciones en curso, para no lanzar dos veces la misma.
  final Set<int> _inFlight = {};

  /// La clave se lee una vez: el almacenamiento seguro es lento y no cambia
  /// durante la sesión.
  Future<String?>? _apiKey;

  /// Traduce el capítulo si toca.
  ///
  /// Es idempotente: si ya está traducido con la configuración actual, o si no
  /// hay nada que traducir, no hace nada. Se llama en cada cambio de capítulo
  /// del lector y de los ajustes, que es la forma de no tener que sincronizar
  /// nada entre ambos.
  Future<void> sync({
    required int chapterNumber,
    required String? html,
    bool? enabled,
  }) async {
    if (!mounted) return;

    final settings =
        _ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    final shouldTranslate = enabled ?? settings.translationAutoTranslate;
    final config = await _configFor(settings);
    if (!mounted) return;

    if (state.config?.identity != config.identity) {
      state = state.copyWith(
        config: config,
        chapters: const {},
        clearError: true,
      );
    }

    if (!shouldTranslate || html == null || html.isEmpty) {
      _forget(chapterNumber);
      return;
    }
    if (!config.needsTranslation) {
      // Origen y destino iguales: pedir la traducción sería gastar red para
      // devolver el mismo texto.
      _forget(chapterNumber);
      return;
    }
    if (state.chapters.containsKey(chapterNumber)) return;
    if (_inFlight.contains(chapterNumber)) return;

    await _translate(chapterNumber, html, config);
  }

  /// Traduce el capítulo ahora, aunque la traducción automática esté apagada.
  Future<void> translateNow({
    required int chapterNumber,
    required String? html,
  }) => sync(chapterNumber: chapterNumber, html: html, enabled: true);

  /// Descarta la traducción de un capítulo y la vuelve a pedir.
  Future<void> retranslate({
    required int chapterNumber,
    required String? html,
  }) async {
    _forget(chapterNumber);
    if (!mounted) return;
    final settings =
        _ref.read(settingsProvider).valueOrNull ?? const SettingsEntity();
    final config = await _configFor(settings);
    if (mounted) {
      await _translate(chapterNumber, html ?? '', config, refresh: true);
    }
  }

  void clear() {
    _forget(null);
  }

  Future<void> _translate(
    int chapterNumber,
    String html,
    TranslationConfig config, {
    bool refresh = false,
  }) async {
    _inFlight.add(chapterNumber);
    state = state.copyWith(
      translating: {...state.translating, chapterNumber},
      clearError: true,
    );

    final result = await _ref
        .read(translationRepositoryProvider)
        .translateChapter(
          refresh: refresh,
          chapterNumber: chapterNumber,
          html: html,
          config: config,
        );

    _inFlight.remove(chapterNumber);
    if (!mounted) return;

    if (result is Success<TranslatedChapter>) {
      final translated = result.data;
      state = state.copyWith(
        chapters: {
          for (final item in state.chapters.entries)
            if ((item.key - chapterNumber).abs() <= 3) item.key: item.value,
          chapterNumber: translated,
        },
        translating: {...state.translating}..remove(chapterNumber),
        clearError: true,
      );
      Dbg.log(
        'TRACE tr: chapter $chapterNumber translated to ${translated.targetLanguage}',
      );
      return;
    }

    state = state.copyWith(
      translating: {...state.translating}..remove(chapterNumber),
      error: (result as Failure<TranslatedChapter>).error.message,
      errorChapter: chapterNumber,
    );
    Dbg.log('TRACE tr: chapter $chapterNumber failed: ${state.error}');
  }

  Future<TranslationConfig> _configFor(SettingsEntity settings) async {
    // El almacén seguro sólo se toca cuando el proveedor sabe usar una clave:
    // los que no, no la usan y la lectura no es gratis.
    final key = settings.translationProvider.usesApiKey
        ? await _readApiKey()
        : null;
    return TranslationConfig.fromSettings(settings, apiKey: key);
  }

  Future<String?> _readApiKey() async =>
      _apiKey ??= await _ref.read(translationApiKeyProvider.future);

  /// Olvida la traducción de un capítulo, o de todos si [chapterNumber] es null.
  ///
  /// No se borra la de los capítulos en vuelo: su resultado sigue siendo
  /// válido y al volver atrás se reutiliza.
  void _forget(int? chapterNumber) {
    if (chapterNumber == null) {
      if (state.chapters.isEmpty) return;
      state = state.copyWith(chapters: const {}, clearError: true);
      return;
    }
    if (!state.chapters.containsKey(chapterNumber)) return;
    final chapters = Map<int, TranslatedChapter>.of(state.chapters)
      ..remove(chapterNumber);
    state = state.copyWith(chapters: chapters, clearError: true);
  }
}
