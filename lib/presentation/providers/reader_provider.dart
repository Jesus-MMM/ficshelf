import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chapter_entity.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../../core/errors/result.dart';
import '../providers/work_provider.dart';
import 'history_provider.dart';
import '../../core/utils/trace.dart';

class ReaderState {
  final int workId;
  final int currentChapter;
  final int totalChapters;
  final List<AsyncValue<ChapterEntity>> chapters;
  final double scrollPosition;
  final bool isLoading;
  final bool showSettings;
  final String? error;

  /// Título de la obra, cacheado para poder guardar el historial sin tener que
  /// esperar a la ficha en cada escritura de progreso.
  final String? workTitle;

  /// Progreso guardado de esta obra en el capítulo anterior al actual.
  ///
  /// Sirve para ofrecer "continue where you left off" y para no perder la
  /// posición al cambiar de capítulo y volver atrás.
  final ReadingHistoryEntity? savedProgress;

  const ReaderState({
    required this.workId,
    this.currentChapter = 1,
    this.totalChapters = 1,
    this.chapters = const [],
    this.scrollPosition = 0,
    this.isLoading = false,
    this.showSettings = false,
    this.error,
    this.workTitle,
    this.savedProgress,
  });

  /// Capítulo que se está mostrando ahora mismo, si ya está descargado.
  ChapterEntity? get currentEntity {
    for (final chapter in chapters) {
      final value = chapter.valueOrNull;
      if (value != null && value.number == currentChapter) return value;
    }
    return null;
  }

  /// Palabras del capítulo actual.
  ///
  /// AO3 no siempre las trae; cuando faltan se cuentan sobre el texto real que
  /// se ha descargado, en lugar de inventar una cifra fija.
  static final _wordCounts = Expando<int>();
  static final _word = RegExp(r'\S+');

  int get currentWordCount {
    final entity = currentEntity;
    if (entity == null) return 0;
    if (entity.words > 0) return entity.words;
    final text = entity.text;
    if (text == null || text.isEmpty) return 0;
    return _wordCounts[entity] ??= _word.allMatches(text).length;
  }

  /// Título del capítulo, con reserva al número si AO3 no lo trae.
  String get currentTitle {
    final title = currentEntity?.title;
    if (title == null || title.trim().isEmpty) return 'Chapter $currentChapter';
    return title;
  }

  /// Hay progreso guardado en el mismo capítulo que se está abriendo.
  bool get hasSavedPositionInThisChapter =>
      savedProgress != null &&
      savedProgress!.chapterNumber == currentChapter &&
      savedProgress!.scrollPosition > 0;

  ReaderState copyWith({
    int? workId,
    int? currentChapter,
    int? totalChapters,
    List<AsyncValue<ChapterEntity>>? chapters,
    double? scrollPosition,
    bool? isLoading,
    bool? showSettings,
    bool clearError = false,
    String? error,
    String? workTitle,
    ReadingHistoryEntity? savedProgress,
  }) => ReaderState(
    workId: workId ?? this.workId,
    currentChapter: currentChapter ?? this.currentChapter,
    totalChapters: totalChapters ?? this.totalChapters,
    chapters: chapters ?? this.chapters,
    scrollPosition: scrollPosition ?? this.scrollPosition,
    isLoading: isLoading ?? this.isLoading,
    showSettings: showSettings ?? this.showSettings,
    error: clearError ? null : (error ?? this.error),
    workTitle: workTitle ?? this.workTitle,
    savedProgress: savedProgress ?? this.savedProgress,
  );
}

final readerProvider = StateNotifierProvider.autoDispose
    .family<ReaderNotifier, ReaderState, int>((ref, workId) {
      final reader = ReaderNotifier(ref, workId);
      ref.onCancel(() {
        // Mantener el provider vivo sólo hasta volcar la última posición.
        final link = ref.keepAlive();
        unawaited(reader.closeSession().whenComplete(link.close));
      });
      return reader;
    });

class ReaderNotifier extends StateNotifier<ReaderState> {
  final Ref _ref;

  /// Descargas de capítulos en curso. Permite compartir una misma petición
  /// entre el prefetch y una navegación del usuario sin duplicar el request
  /// (importante: las peticiones vía WebView se serializan en una cola FIFO).
  final Map<int, Future<Result<ChapterEntity>>> _inFlight = {};
  Timer? _prefetchTimer;
  Timer? _progressWriteTimer;

  /// Último offset informado por el scroll, pendiente de escribir.
  double? _pendingOffset;

  /// El usuario llegó al final del capítulo actual.
  bool _reachedChapterEnd = false;

  static const Duration _progressWriteDelay = Duration(seconds: 2);

  ReaderNotifier(this._ref, int workId) : super(ReaderState(workId: workId));

  ChapterEntity? _getCached(int chapterNumber) {
    for (final c in state.chapters) {
      final v = c.valueOrNull;
      if (v != null && v.number == chapterNumber) return v;
    }
    return null;
  }

  /// Descarga compartida: si ya hay una petición en curso para el capítulo,
  /// se reutiliza en vez de lanzar otra.
  Future<Result<ChapterEntity>> _fetchChapter(int chapterNumber) {
    final existing = _inFlight[chapterNumber];
    if (existing != null) return existing;
    final future = _ref
        .read(workRepositoryProvider)
        .getChapter(state.workId, chapterNumber)
        .whenComplete(() {
          Dbg.log('TRACE rp: _fetchChapter($chapterNumber) future completed');
          _inFlight.remove(chapterNumber);
        });
    _inFlight[chapterNumber] = future;
    Dbg.log('TRACE rp: _fetchChapter($chapterNumber) future created');
    return future;
  }

  Future<int> _resolveTotalChapters() async {
    if (state.totalChapters > 0) return state.totalChapters;
    try {
      final work = await _ref.read(workDetailsProvider(state.workId).future);
      if (mounted) state = state.copyWith(totalChapters: work.nchapters);
      return work.nchapters;
    } catch (_) {
      return state.totalChapters;
    }
  }

  Future<void> loadChapter(int chapterNumber) async {
    _prefetchTimer?.cancel();
    if (state.currentChapter != chapterNumber) {
      unawaited(flushProgress());
      _reachedChapterEnd = false;
    }
    final cached = _getCached(chapterNumber) != null;
    final saved = state.savedProgress;
    state = state.copyWith(
      isLoading: !cached,
      currentChapter: chapterNumber,
      scrollPosition: saved?.chapterNumber == chapterNumber
          ? saved!.scrollPosition
          : 0,
      clearError: true,
    );
    if (!cached) {
      Dbg.log('TRACE rp: loadChapter($chapterNumber) start');
      final result = await _fetchChapter(chapterNumber);
      Dbg.log(
        'TRACE rp: loadChapter($chapterNumber) done success=${result is Success<ChapterEntity>}',
      );
      if (!mounted || state.currentChapter != chapterNumber) return;
      if (result is Success<ChapterEntity>) {
        final chapter = result.data;
        final chapters = List<AsyncValue<ChapterEntity>>.from(state.chapters);
        final idx = chapters.indexWhere(
          (c) => c.valueOrNull?.number == chapterNumber,
        );
        if (idx >= 0) {
          chapters[idx] = AsyncValue.data(chapter);
        } else {
          chapters.add(AsyncValue.data(chapter));
        }
        // Total real de capítulos: viene en el selector de la página
        // descargada (AO3 lo incluye en cada página de obra/capítulo). Antes
        // dependía solo de la ficha de la obra; si esa fallaba (p. ej.
        // Cloudflare), el lector quedaba clavado en "1/1" con la lista de
        // capítulos vacía y sin botón Next.
        final total = chapter.totalChapters;
        state = state.copyWith(
          isLoading: false,
          chapters: chapters
              .where(
                (c) =>
                    ((c.valueOrNull?.number ?? 0) - state.currentChapter)
                        .abs() <=
                    3,
              )
              .toList(),
          totalChapters: total != null && total > state.totalChapters
              ? total
              : null,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: (result as Failure).error.message,
        );
        // La ficha de obra (FutureProvider) cachea fallos para siempre;
        // invalidar permite que el reintento y _resolveTotalChapters vuelvan
        // a funcionar.
        _ref.invalidate(workDetailsProvider(state.workId));
        return;
      }
    }

    unawaited(_resolveTotalChapters());
    _schedulePrefetch(chapterNumber + 1);
  }

  int prefetchCount = 1;
  void _schedulePrefetch(int chapterNumber) {
    _prefetchTimer?.cancel();
    final count = prefetchCount;
    final limit = state.currentChapter + count.clamp(0, 3);
    while (chapterNumber <= limit && _getCached(chapterNumber) != null) {
      chapterNumber++;
    }
    if (chapterNumber > limit || chapterNumber > state.totalChapters) return;
    final original = state.currentChapter;
    _prefetchTimer = Timer(const Duration(milliseconds: 1500), () async {
      await _prefetchChapter(chapterNumber);
      if (mounted &&
          state.currentChapter == original &&
          _getCached(chapterNumber) != null) {
        _schedulePrefetch(chapterNumber + 1);
      }
    });
  }

  Future<void> _prefetchChapter(int chapterNumber) async {
    if (!mounted) return;
    if (_getCached(chapterNumber) != null ||
        _inFlight.containsKey(chapterNumber)) {
      return;
    }
    final result = await _fetchChapter(chapterNumber);
    if (!mounted) return;
    if (result is Success<ChapterEntity>) {
      final chapter = result.data;
      final chapters = List<AsyncValue<ChapterEntity>>.from(state.chapters);
      final idx = chapters.indexWhere(
        (c) => c.valueOrNull?.number == chapterNumber,
      );
      if (idx >= 0) {
        chapters[idx] = AsyncValue.data(chapter);
      } else {
        chapters.add(AsyncValue.data(chapter));
      }
      // Solo se actualiza la caché de capítulos (sin spinner ni cambio de
      // capítulo visible); se adopta el total si el capítulo lo trae.
      final total = chapter.totalChapters;
      state = state.copyWith(
        chapters: chapters
            .where(
              (c) =>
                  ((c.valueOrNull?.number ?? 0) - state.currentChapter).abs() <=
                  3,
            )
            .toList(),
        totalChapters: total != null && total > state.totalChapters
            ? total
            : null,
      );
    }
    // En fallo se ignora en silencio: al navegar, loadChapter lo reintentará.
  }

  void nextChapter() {
    if (state.currentChapter < state.totalChapters) {
      loadChapter(state.currentChapter + 1);
    }
  }

  void previousChapter() {
    if (state.currentChapter > 1) {
      loadChapter(state.currentChapter - 1);
    }
  }

  void setScrollPosition(double position) {
    state = state.copyWith(scrollPosition: position);
  }

  void toggleSettings() {
    state = state.copyWith(showSettings: !state.showSettings);
  }

  // Progreso de lectura -------------------------------------------------------

  /// Lee el progreso guardado de la obra para poder restaurarlo.
  ///
  /// Se llama una sola vez al abrir el lector: el historial es local (Hive),
  /// así que no añade latencia perceptible y evita unawriting sin sentido.
  Future<void> loadSavedProgress() async {
    final result = await _ref
        .read(historyRepositoryProvider)
        .getReadingProgress(state.workId);
    if (!mounted) return;
    final entry = result.when((progress) => progress, (error) => null);
    state = state.copyWith(savedProgress: entry, workTitle: entry?.workTitle);
    // El guardado local nunca debe esperar una petición de red.
    unawaited(_resolveWorkTitle());
  }

  /// Registra la posición de scroll sin escribir en disco en cada pixel.
  ///
  /// El scroll dispara cientos de eventos por capítulo; el progreso se agrupa y
  /// se escribe cada [_progressWriteDelay], y siempre al cambiar de capítulo o
  /// al salir del lector.
  void reportScrollPosition(double offset) {
    _pendingOffset = offset;
    _progressWriteTimer ??= Timer(_progressWriteDelay, flushProgress);
  }

  Future<Result<void>>? _lastWrite;

  Future<void> flushProgress({bool completed = false}) async {
    final offset = _pendingOffset;
    if (offset == null && !completed) return;
    _progressWriteTimer?.cancel();
    _progressWriteTimer = null;
    _pendingOffset = null;
    final entry = ReadingHistoryEntity(
      id: historyIdFor(state.workId, state.currentChapter),
      workId: state.workId,
      workTitle: state.workTitle,
      chapterNumber: state.currentChapter,
      scrollPosition: offset ?? state.scrollPosition,
      lastReadAt: DateTime.now(),
      completed:
          completed ||
          (_reachedChapterEnd &&
              state.totalChapters > 0 &&
              state.currentChapter >= state.totalChapters),
    );
    _lastWrite = _ref
        .read(historyRepositoryProvider)
        .saveReadingProgress(entry);
    await _lastWrite;
  }

  Future<void> markChapterFinished() async {
    if (_reachedChapterEnd) return;
    _reachedChapterEnd = true;
    await flushProgress(
      completed:
          state.totalChapters > 0 &&
          state.currentChapter >= state.totalChapters,
    );
  }

  Future<void> closeSession() async {
    _prefetchTimer?.cancel();
    await flushProgress();
    if (_lastWrite == null) return;
    await _lastWrite;
    if (!mounted) return;
    _ref
      ..invalidate(readingHistoryProvider)
      ..invalidate(continueReadingProvider)
      ..invalidate(readingProgressProvider(state.workId));
  }

  Future<void> _resolveWorkTitle() async {
    if (state.workTitle != null) return;
    try {
      final work = await _ref.read(workDetailsProvider(state.workId).future);
      if (mounted && work.title != null) {
        state = state.copyWith(workTitle: work.title);
      }
    } catch (_) {
      // Sin conexión se guarda igualmente el progreso por id.
    }
  }

  /// Posición guardada para el capítulo que se está abriendo, si la hay.
  ///
  /// Devuelve `null` cuando no había progreso o el progreso era de otro
  /// capítulo: en ese caso el capítulo se abre desde el principio.
  double? get positionToRestore {
    if (!state.hasSavedPositionInThisChapter) return null;
    return state.savedProgress!.scrollPosition;
  }

  @override
  void dispose() {
    _prefetchTimer?.cancel();
    _progressWriteTimer?.cancel();

    super.dispose();
  }
}

/// Clave de la entrada de historial de un capítulo.
///
/// Estable y derivada del par obra/capítulo para que reabrir el mismo capítulo
/// sobrescriba su progreso en vez de acumular entradas.
String historyIdFor(int workId, int chapterNumber) =>
    'work_${workId}_ch_$chapterNumber';
