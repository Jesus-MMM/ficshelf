import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/result.dart';
import '../../core/utils/debouncer.dart';
import '../../domain/entities/search_history_entity.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/repositories/search_repository.dart';
import '../../data/repositories/search_repository_impl.dart';
import 'database_provider.dart';
import 'settings_provider.dart';

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  final remote = ref.read(ao3RemoteDataSourceProvider);
  final db = ref.read(databaseProvider);
  return SearchRepositoryImpl(remoteDataSource: remote, database: db);
});

class SearchState {
  final List<WorkEntity> results;
  final bool isLoading;
  final String? error;
  final int totalResults;
  final int currentPage;
  final String query;

  /// Filtros que están viendo activa la aplicación (incluye la consulta).
  final SearchFilters? filters;

  /// Verdadero mientras se pide la página siguiente: la lista sigue visible y
  /// se muestra un indicador al final en vez de un spinner a pantalla completa.
  final bool isLoadingMore;

  const SearchState({
    this.results = const [],
    this.isLoading = false,
    this.error,
    this.totalResults = 0,
    this.currentPage = 1,
    this.query = '',
    this.filters,
    this.isLoadingMore = false,
  });

  /// No hay nada que mostrar todavía (ni siquiera se ha buscado).
  bool get isIdle => query.isEmpty && (filters?.anyField?.isEmpty ?? true);

  /// Hay resultados que ya se han cargado.
  bool get hasResults => results.isNotEmpty;

  /// Se puede pedir la página siguiente.
  bool get canLoadMore =>
      !isLoading &&
      !isLoadingMore &&
      results.length < totalResults &&
      totalResults > 0;

  SearchState copyWith({
    List<WorkEntity>? results,
    bool? isLoading,
    String? error,
    bool clearError = false,
    int? totalResults,
    int? currentPage,
    String? query,
    SearchFilters? filters,
    bool? isLoadingMore,
  }) => SearchState(
    results: results ?? this.results,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : error,
    totalResults: totalResults ?? this.totalResults,
    currentPage: currentPage ?? this.currentPage,
    query: query ?? this.query,
    filters: filters ?? this.filters,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
  );
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>((
  ref,
) {
  return SearchNotifier(ref);
});

/// Búsquedas recientes, para la pantalla en reposo.
final searchHistoryProvider = FutureProvider<List<SearchHistoryEntity>>((ref) {
  return ref.read(searchProvider.notifier).getSearchHistory();
});

class SearchNotifier extends StateNotifier<SearchState> {
  SearchNotifier(this._ref) : super(const SearchState());

  final Ref _ref;
  final Debouncer _debouncer = Debouncer(
    delay: const Duration(milliseconds: 400),
  );

  SearchRepository get _repository => _ref.read(searchRepositoryProvider);

  /// Lanza una búsqueda desde cero, aplicando [filters] como base.
  ///
  /// Sólo graba en el historial cuando [saveToHistory] es verdadero: las
  /// búsquedas intermedias con debounce disparan esto por cada tecla, y si
  /// todas grabaran, "Recent searches" se llenaría de prefijos y repetidos.
  Future<void> search(
    String query, {
    SearchFilters? filters,
    bool saveToHistory = false,
  }) async {
    final base = filters ?? state.filters ?? const SearchFilters();
    final effective = base.copyWith(
      anyField: query.trim().isNotEmpty ? query.trim() : base.anyField,
      page: 1,
    );

    // Sin consulta ni filtros no hay nada que pedir: se muestra el estado en
    // reposo en lugar de gastar una petición.
    if ((effective.anyField?.isEmpty ?? true) &&
        (effective.fandoms?.isEmpty ?? true) &&
        (effective.tags?.isEmpty ?? true) &&
        (effective.author?.isEmpty ?? true) &&
        (effective.title?.isEmpty ?? true) &&
        (effective.characters?.isEmpty ?? true)) {
      state = SearchState(filters: effective, query: query.trim());
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      query: query.trim(),
      filters: effective,
    );

    final result = await _repository.searchWithTotal(effective);
    if (!mounted) return;

    // Linear en vez de result.when(): el registro en el historial se espera
    // dentro del mismo camino, para que submit() no acabe antes de grabar.
    if (result is Failure<Map<String, dynamic>>) {
      state = state.copyWith(isLoading: false, error: result.error.message);
      return;
    }

    final data = (result as Success<Map<String, dynamic>>).data;
    final works = data['results'] as List<WorkEntity>? ?? const [];
    final total = data['totalResults'] as int? ?? 0;
    state = state.copyWith(
      results: works,
      isLoading: false,
      totalResults: total,
      currentPage: 1,
    );
    if (saveToHistory) await recordSearch(query);
  }

  /// Vuelve al estado en reposo manteniendo los filtros elegidos.
  ///
  /// Limpia también los resultados: si no, al borrar el texto del campo la
  /// lista seguiría mostrando las obras de la consulta anterior.
  void clear() {
    _debouncer.cancel();
    state = SearchState(filters: state.filters);
  }

  /// Quita una entrada del historial sin tocar el resto.
  Future<void> removeHistoryEntry(String id) async {
    final result = await _repository.deleteSearchHistory(id);
    if (result is Failure<void>) return;
    _ref.invalidate(searchHistoryProvider);
  }

  /// Aplica sólo los filtros conservando la consulta actual.
  ///
  /// No graba en el historial: la consulta ya está grabada de su envío, y
  /// aplicar filtros no es una búsqueda nueva.
  Future<void> applyFilters(SearchFilters filters) => search(
    state.query,
    filters: filters.copyWith(anyField: filters.anyField),
  );

  void debouncedSearch(String query) {
    _debouncer(() => search(query));
  }

  /// Ejecuta una búsqueda como envío explícito del usuario (tecla de buscar):
  /// es el único camino que alimenta el historial.
  Future<void> submit(String query) => search(query, saveToHistory: true);

  Future<void> loadMore() async {
    if (!state.canLoadMore) return;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true, clearError: true);

    final result = await _repository.searchWithTotal(
      (state.filters ?? const SearchFilters()).copyWith(page: nextPage),
    );
    if (!mounted) return;

    result.when(
      (data) {
        final newResults = data['results'] as List<WorkEntity>? ?? const [];
        state = state.copyWith(
          results: [...state.results, ...newResults],
          isLoadingMore: false,
          currentPage: nextPage,
          totalResults: data['totalResults'] as int? ?? state.totalResults,
        );
      },
      (error) {
        state = state.copyWith(isLoadingMore: false, error: error.message);
      },
    );
  }

  Future<List<SearchHistoryEntity>> getSearchHistory() async {
    final result = await _repository.getSearchHistory();
    return result.when((history) => history, (error) => const []);
  }

  /// Guarda la consulta en el historial local, si el usuario lo tiene activado.
  ///
  /// Deduplica por consulta normalizada: la versión anterior de la misma
  /// búsqueda se elimina y la nueva queda arriba, sin repetidos. Si el notifier
  /// se ha desechado a mitad (app cerrada), se retira sin tocar providers.
  Future<void> saveSearchHistory(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || !mounted) return;

    final existing = await _repository.getSearchHistory();
    if (!mounted) return;
    final normalized = trimmed.toLowerCase();
    await existing.when((history) async {
      for (final entry in history) {
        if (entry.query.trim().toLowerCase() == normalized) {
          await _repository.deleteSearchHistory(entry.id);
        }
      }
    }, (error) => null);
    if (!mounted) return;

    final result = await _repository.saveSearchHistory(
      SearchHistoryEntity(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        query: trimmed,
        timestamp: DateTime.now(),
      ),
    );
    if (result is Failure<void> || !mounted) return;
    _ref.invalidate(searchHistoryProvider);
  }

  /// Registra la consulta en el historial local si el usuario lo permite.
  Future<void> recordSearch(String query) async {
    final enabled =
        _ref.read(settingsProvider).valueOrNull?.saveSearchHistory ?? true;
    if (!enabled) return;
    await saveSearchHistory(query);
  }

  Future<void> clearHistory() async {
    await _repository.clearSearchHistory();
    _ref.invalidate(searchHistoryProvider);
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }
}
