import 'dart:developer' as dev;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/debouncer.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/search_history_entity.dart';
import '../../domain/repositories/search_repository.dart';
import '../../data/repositories/search_repository_impl.dart';
import 'database_provider.dart';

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
  final SearchFilters? filters;

  const SearchState({
    this.results = const [],
    this.isLoading = false,
    this.error,
    this.totalResults = 0,
    this.currentPage = 1,
    this.query = '',
    this.filters,
  });

  SearchState copyWith({
    List<WorkEntity>? results,
    bool? isLoading,
    String? error,
    int? totalResults,
    int? currentPage,
    String? query,
    SearchFilters? filters,
  }) =>
      SearchState(
        results: results ?? this.results,
        isLoading: isLoading ?? this.isLoading,
        error: error,
        totalResults: totalResults ?? this.totalResults,
        currentPage: currentPage ?? this.currentPage,
        query: query ?? this.query,
        filters: filters ?? this.filters,
      );
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>((ref) {
  return SearchNotifier(ref.read(searchRepositoryProvider));
});

class SearchNotifier extends StateNotifier<SearchState> {
  final SearchRepository _searchRepository;
  final Debouncer _debouncer = Debouncer(delay: const Duration(milliseconds: 400));

  SearchNotifier(this._searchRepository) : super(const SearchState());

  Future<void> search(String query, {SearchFilters? filters}) async {
    dev.log('[SearchNotifier] search() called: query="$query", '
        'filters.fandoms="${filters?.fandoms}", filters.anyField="${filters?.anyField}"',
        name: 'ao3.debug');
    if (query.isEmpty && (filters?.anyField == null || filters!.anyField!.isEmpty) && filters?.fandoms == null) {
      dev.log('[SearchNotifier] Empty query, no filters — skipping search', name: 'ao3.debug');
      return;
    }
    state = state.copyWith(isLoading: true, query: query, error: null);
    final effectiveFilters = (filters ?? const SearchFilters()).copyWith(
      anyField: query.isNotEmpty ? query : (filters?.anyField),
      page: 1,
    );
    dev.log('[SearchNotifier] effectiveFilters: anyField="${effectiveFilters.anyField}", '
        'fandoms="${effectiveFilters.fandoms}", page=${effectiveFilters.page}',
        name: 'ao3.debug');
    state = state.copyWith(filters: effectiveFilters);
    final result = await _searchRepository.searchWithTotal(effectiveFilters);
    result.when(
      (data) {
        final works = data['results'] as List<WorkEntity>? ?? [];
        final total = data['totalResults'] as int? ?? 0;
        dev.log('[SearchNotifier] SUCCESS: ${works.length} works, totalResults=$total',
            name: 'ao3.debug');
        state = state.copyWith(
          results: works,
          isLoading: false,
          totalResults: total,
          currentPage: 1,
        );
      },
      (error) {
        dev.log('[SearchNotifier] ERROR: ${error.message}', name: 'ao3.debug');
        state = state.copyWith(isLoading: false, error: error.message);
      },
    );
  }

  void debouncedSearch(String query) {
    _debouncer(() => search(query));
  }

  Future<void> loadMore() async {
    dev.log('[SearchNotifier] loadMore() called: currentPage=${state.currentPage}',
        name: 'ao3.debug');
    if (state.isLoading) return;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoading: true);
    final currentFilters = state.filters ?? const SearchFilters();
    dev.log('[SearchNotifier] loadMore: fetching page $nextPage with anyField="${currentFilters.anyField}"',
        name: 'ao3.debug');
    final result = await _searchRepository.searchWithTotal(
      currentFilters.copyWith(page: nextPage),
    );
    result.when(
      (data) {
        final newResults = data['results'] as List<WorkEntity>? ?? [];
        dev.log('[SearchNotifier] loadMore SUCCESS: ${newResults.length} new works, '
            'totalResults=${data['totalResults']}',
            name: 'ao3.debug');
        state = state.copyWith(
          results: [...state.results, ...newResults],
          isLoading: false,
          currentPage: nextPage,
        );
      },
      (error) {
        dev.log('[SearchNotifier] loadMore ERROR: ${error.message}', name: 'ao3.debug');
        state = state.copyWith(isLoading: false, error: error.message);
      },
    );
  }

  Future<List<SearchHistoryEntity>> getSearchHistory() async {
    final result = await _searchRepository.getSearchHistory();
    return result.when(
      (history) => history,
      (error) => [],
    );
  }

  Future<void> saveSearchHistory(String query) async {
    await _searchRepository.saveSearchHistory(SearchHistoryEntity(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      query: query,
      timestamp: DateTime.now(),
    ));
  }

  Future<void> clearHistory() async {
    await _searchRepository.clearSearchHistory();
  }

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }
}
