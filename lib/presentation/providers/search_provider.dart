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
  final int? pages;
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
    this.pages,
    this.query = '',
    this.filters,
    this.isLoadingMore = false,
  });

  /// No hay nada que mostrar todavía (ni siquiera se ha buscado).
  bool get isIdle =>
      query.isEmpty &&
      !isLoading &&
      error == null &&
      results.isEmpty &&
      pages == null;

  /// Hay resultados que ya se han cargado.
  bool get hasResults => results.isNotEmpty;

  /// Se puede pedir la página siguiente.
  bool get canLoadMore =>
      !isLoading &&
      !isLoadingMore &&
      (pages == null ? results.length < totalResults : currentPage < pages!);

  SearchState copyWith({
    List<WorkEntity>? results,
    bool? isLoading,
    String? error,
    bool clearError = false,
    int? totalResults,
    int? currentPage,
    int? pages,
    String? query,
    SearchFilters? filters,
    bool? isLoadingMore,
  }) => SearchState(
    results: results ?? this.results,
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : error,
    totalResults: totalResults ?? this.totalResults,
    currentPage: currentPage ?? this.currentPage,
    pages: pages ?? this.pages,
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
  int _request = 0;
  static final _separator = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static String _normalize(String text) =>
      text.toLowerCase().replaceAll(_separator, ' ').trim();

  static String _mainTitle(String query) {
    final prefix = query.split(RegExp(r'[:：]')).first.trim();
    return _normalize(prefix).contains(' ') ? prefix : query.trim();
  }

  // Mantener el orden de AO3 entre obras de la misma prioridad.
  static List<WorkEntity> _rank(List<WorkEntity> works, String query) {
    final exact = <WorkEntity>[];
    final prefix = <WorkEntity>[];
    final contains = <WorkEntity>[];
    final other = <WorkEntity>[];
    for (final work in works) {
      final title = _normalize(work.title ?? '');
      if (title == query) {
        exact.add(work);
      } else if (title.startsWith('$query ')) {
        prefix.add(work);
      } else if (' $title '.contains(' $query ')) {
        contains.add(work);
      } else {
        other.add(work);
      }
    }
    return [...exact, ...prefix, ...contains, ...other];
  }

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
    _debouncer.cancel();
    final request = ++_request;
    final base = filters ?? state.filters ?? const SearchFilters();
    final effective = base.copyWith(
      anyField: query.trim().isEmpty ? (filters?.anyField ?? '') : query.trim(),
      page: 1,
    );

    // Sin consulta ni filtros no hay nada que pedir: se muestra el estado en
    // reposo en lugar de gastar una petición.
    if ((effective.anyField?.isEmpty ?? true) &&
        effective.advanced.isEmpty &&
        effective.rating == null &&
        effective.completionStatus == null &&
        effective.minWords == null &&
        effective.maxWords == null) {
      state = SearchState(filters: effective, query: query.trim());
      return;
    }

    state = SearchState(
      isLoading: true,
      query: query.trim(),
      filters: effective,
    );

    final key = _normalize(
      effective.title?.trim().isNotEmpty == true ? effective.title! : query,
    );
    final byRelevance =
        effective.sortColumn == '_score' &&
        effective.sortDirection == 'desc' &&
        key.isNotEmpty;
    // AO3 puede interpretar los dos puntos y guiones como sintaxis de
    // búsqueda. Localizamos por el título principal y comparamos también
    // el subtítulo antes de decidir el orden, incluso al paginar.
    final prefix = _mainTitle(query);
    final hasSubtitle =
        byRelevance &&
        (effective.title?.isEmpty ?? true) &&
        prefix != query.trim();
    final explicitTitle = effective.title?.trim() ?? '';
    final remote = explicitTitle.isNotEmpty && byRelevance
        ? effective.copyWith(title: _mainTitle(explicitTitle))
        : hasSubtitle
        ? effective.copyWith(anyField: prefix)
        : effective;
    final result = await _repository.searchWithTotal(remote);
    if (!mounted || request != _request) return;
    final data = result is Success<Map<String, dynamic>> ? result.data : null;
    final general =
        data?['results'] as List<WorkEntity>? ?? const <WorkEntity>[];
    var works = byRelevance ? _rank(general, key) : general;

    // La coincidencia exacta puede estar en otra página o quedar fuera por
    // la sintaxis de la búsqueda libre. Consultar el título con los mismos filtros.
    if (byRelevance &&
        (effective.title?.isEmpty ?? true) &&
        (saveToHistory || key.split(' ').length >= 3) &&
        (works.isEmpty || _normalize(works.first.title ?? '') != key) &&
        (works.isEmpty ||
            hasSubtitle ||
            !_normalize(works.first.title ?? '').startsWith('$key '))) {
      final titles = await _repository.searchWithTotal(
        effective.copyWith(anyField: '', title: hasSubtitle ? prefix : key),
      );
      if (!mounted || request != _request) return;
      if (titles is Success<Map<String, dynamic>>) {
        final matches =
            titles.data['results'] as List<WorkEntity>? ?? const <WorkEntity>[];
        final ids = general.map((w) => w.id).toSet();
        works = _rank([
          ...general,
          for (final work in matches)
            if (_normalize(work.title ?? '').contains(key) && ids.add(work.id))
              work,
        ], key);
      }
    }

    // Linear en vez de result.when(): el registro en el historial se espera
    // dentro del mismo camino, para que submit() no acabe antes de grabar.
    if (result is Failure<Map<String, dynamic>> && works.isEmpty) {
      state = state.copyWith(isLoading: false, error: result.error.message);
      return;
    }

    final total = data?['totalResults'] as int? ?? general.length;
    state = state.copyWith(
      results: works,
      isLoading: false,
      totalResults: total < works.length ? works.length : total,
      pages: data?['pages'] as int? ?? (total / 20).ceil(),
      currentPage: 1,
      filters: remote,
    );
    if (saveToHistory) await recordSearch(query);
  }

  /// Vuelve al estado en reposo manteniendo los filtros elegidos.
  ///
  /// Limpia también los resultados: si no, al borrar el texto del campo la
  /// lista seguiría mostrando las obras de la consulta anterior.
  void clear() {
    _debouncer.cancel();
    _request++;
    state = SearchState(
      filters: state.filters?.copyWith(anyField: '', page: 1),
    );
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
    if (query.trim().isEmpty) return clear();
    _request++;
    _debouncer(() => search(query));
  }

  /// Ejecuta una búsqueda como envío explícito del usuario (tecla de buscar):
  /// es el único camino que alimenta el historial.
  Future<void> submit(String query) => search(query, saveToHistory: true);

  Future<void> loadMore() async {
    if (!state.canLoadMore) return;
    final request = _request;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true, clearError: true);

    final result = await _repository.searchWithTotal(
      (state.filters ?? const SearchFilters()).copyWith(page: nextPage),
    );
    if (!mounted || request != _request) return;

    result.when(
      (data) {
        final newResults = data['results'] as List<WorkEntity>? ?? const [];
        final ids = state.results.map((work) => work.id).toSet();
        final merged = [
          ...state.results,
          ...newResults.where((w) => ids.add(w.id)),
        ];
        final total = data['totalResults'] as int? ?? state.totalResults;
        state = state.copyWith(
          results: merged,
          isLoadingMore: false,
          currentPage: nextPage,
          pages: newResults.isEmpty ? nextPage : data['pages'] as int?,
          totalResults: total < merged.length ? merged.length : total,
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
