import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chapter_entity.dart';
import '../../core/errors/result.dart';
import '../providers/work_provider.dart';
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

  const ReaderState({
    required this.workId,
    this.currentChapter = 1,
    this.totalChapters = 1,
    this.chapters = const [],
    this.scrollPosition = 0,
    this.isLoading = false,
    this.showSettings = false,
    this.error,
  });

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
  }) =>
      ReaderState(
        workId: workId ?? this.workId,
        currentChapter: currentChapter ?? this.currentChapter,
        totalChapters: totalChapters ?? this.totalChapters,
        chapters: chapters ?? this.chapters,
        scrollPosition: scrollPosition ?? this.scrollPosition,
        isLoading: isLoading ?? this.isLoading,
        showSettings: showSettings ?? this.showSettings,
        error: clearError ? null : (error ?? this.error),
      );
}

final readerProvider = StateNotifierProvider.family<ReaderNotifier, ReaderState, int>(
  (ref, workId) {
    return ReaderNotifier(ref, workId);
  },
);

class ReaderNotifier extends StateNotifier<ReaderState> {
  final Ref _ref;

  /// Descargas de capítulos en curso. Permite compartir una misma petición
  /// entre el prefetch y una navegación del usuario sin duplicar el request
  /// (importante: las peticiones vía WebView se serializan en una cola FIFO).
  final Map<int, Future<Result<ChapterEntity>>> _inFlight = {};
  Timer? _prefetchTimer;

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
    // Capítulo ya descargado (p. ej. por prefetch): cambio instantáneo
    // sin re-descargar.
    if (_getCached(chapterNumber) == null) {
      state = state.copyWith(isLoading: true, currentChapter: chapterNumber, clearError: true);
      Dbg.log('TRACE rp: loadChapter($chapterNumber) start');
      final result = await _fetchChapter(chapterNumber);
      Dbg.log('TRACE rp: loadChapter($chapterNumber) done success=${result is Success<ChapterEntity>}');
      if (!mounted) return;
      if (result is Success<ChapterEntity>) {
        final chapter = result.data;
        final chapters = List<AsyncValue<ChapterEntity>>.from(state.chapters);
        final idx = chapters.indexWhere((c) => c.valueOrNull?.number == chapterNumber);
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
          chapters: chapters,
          totalChapters: total != null && total > state.totalChapters ? total : null,
        );
      } else {
        state = state.copyWith(isLoading: false, error: (result as Failure).error.message);
        // La ficha de obra (FutureProvider) cachea fallos para siempre;
        // invalidar permite que el reintento y _resolveTotalChapters vuelvan
        // a funcionar.
        _ref.invalidate(workDetailsProvider(state.workId));
        return;
      }
    }

    if (!mounted) return;
    state = state.copyWith(
      isLoading: false,
      currentChapter: chapterNumber,
      clearError: true,
    );
    unawaited(_resolveTotalChapters());
    _schedulePrefetch(chapterNumber + 1);
  }

  /// Programa la descarga en segundo plano del siguiente capítulo para que el
  /// cambio sea instantáneo. Solo UN capítulo adelante: descargar toda la obra
  /// adelantada generaría decenas de requests y AO3 limita la tasa de peticiones.
  void _schedulePrefetch(int chapterNumber) {
    _prefetchTimer?.cancel();
    if (chapterNumber <= 0) return;
    final total = state.totalChapters;
    if (total > 0 && chapterNumber > total) return;
    if (_getCached(chapterNumber) != null || _inFlight.containsKey(chapterNumber)) return;
    // Pequeño delay para priorizar cualquier acción inmediata del usuario
    // (sobre todo si la descarga entra en la cola serializada del WebView).
    _prefetchTimer = Timer(const Duration(milliseconds: 1500), () {
      unawaited(_prefetchChapter(chapterNumber));
    });
  }

  Future<void> _prefetchChapter(int chapterNumber) async {
    if (!mounted) return;
    if (_getCached(chapterNumber) != null || _inFlight.containsKey(chapterNumber)) return;
    final result = await _fetchChapter(chapterNumber);
    if (!mounted) return;
    if (result is Success<ChapterEntity>) {
      final chapter = result.data;
      final chapters = List<AsyncValue<ChapterEntity>>.from(state.chapters);
      final idx = chapters.indexWhere((c) => c.valueOrNull?.number == chapterNumber);
      if (idx >= 0) {
        chapters[idx] = AsyncValue.data(chapter);
      } else {
        chapters.add(AsyncValue.data(chapter));
      }
      // Solo se actualiza la caché de capítulos (sin spinner ni cambio de
      // capítulo visible); se adopta el total si el capítulo lo trae.
      final total = chapter.totalChapters;
      state = state.copyWith(
        chapters: chapters,
        totalChapters: total != null && total > state.totalChapters ? total : null,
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

  @override
  void dispose() {
    _prefetchTimer?.cancel();
    super.dispose();
  }
}
