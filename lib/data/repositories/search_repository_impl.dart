import 'dart:developer' as dev;
import '../../core/errors/result.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/search_history_entity.dart';
import '../../domain/repositories/search_repository.dart';
import '../datasources/remote/ao3_remote_datasource.dart';
import '../database/app_database.dart';
import '../models/search_history_model.dart';
import '../../core/errors/exceptions.dart';

class SearchRepositoryImpl implements SearchRepository {
  final Ao3RemoteDataSource remoteDataSource;
  final AppDatabase database;

  SearchRepositoryImpl({
    required this.remoteDataSource,
    required this.database,
  });

  @override
  Future<Result<List<WorkEntity>>> search(SearchFilters filters) async {
    try {
      dev.log(
        '[Repo Search] filters: anyField="${filters.anyField}", '
        'fandoms="${filters.fandoms}", page=${filters.page}',
        name: 'ao3.debug',
      );
      final result = await remoteDataSource.searchWorks(
        anyField: filters.anyField,
        title: filters.title,
        author: filters.author,
        fandoms: filters.fandoms,
        characters: filters.characters,
        relationships: filters.relationships,
        excludedTags: filters.excludedTags,
        category: filters.category,
        tags: filters.tags,
        language: filters.language,
        rating: filters.rating,
        completionStatus: filters.completionStatus,
        minWords: filters.minWords,
        maxWords: filters.maxWords,
        minHits: filters.minHits,
        maxHits: filters.maxHits,
        minKudos: filters.minKudos,
        maxKudos: filters.maxKudos,
        minBookmarks: filters.minBookmarks,
        maxBookmarks: filters.maxBookmarks,
        minComments: filters.minComments,
        maxComments: filters.maxComments,
        sortColumn: filters.sortColumn,
        sortDirection: filters.sortDirection,
        page: filters.page,
      );
      final works = (result['results'] as List)
          .map((m) => _mapToEntity(m as dynamic))
          .toList();
      dev.log(
        '[Repo Search] Result: ${works.length} works parsed, '
        'totalResults=${result['totalResults']}, pages=${result['pages']}',
        name: 'ao3.debug',
      );
      return Success(works);
    } on NetworkException catch (e) {
      dev.log(
        '[Repo Search] NetworkException: ${e.message}',
        name: 'ao3.debug',
      );
      return Failure(AppFailure(e.message, code: e.code));
    } catch (e) {
      dev.log('[Repo Search] Error: $e', name: 'ao3.debug');
      return Failure(AppFailure('Search failed: $e'));
    }
  }

  @override
  Future<Result<Map<String, dynamic>>> searchWithTotal(
    SearchFilters filters,
  ) async {
    try {
      dev.log(
        '[Repo SearchWithTotal] filters: anyField="${filters.anyField}", '
        'fandoms="${filters.fandoms}", page=${filters.page}',
        name: 'ao3.debug',
      );
      final result = await remoteDataSource.searchWorks(
        anyField: filters.anyField,
        title: filters.title,
        author: filters.author,
        fandoms: filters.fandoms,
        characters: filters.characters,
        relationships: filters.relationships,
        excludedTags: filters.excludedTags,
        category: filters.category,
        tags: filters.tags,
        language: filters.language,
        rating: filters.rating,
        completionStatus: filters.completionStatus,
        minWords: filters.minWords,
        maxWords: filters.maxWords,
        minHits: filters.minHits,
        maxHits: filters.maxHits,
        minKudos: filters.minKudos,
        maxKudos: filters.maxKudos,
        minBookmarks: filters.minBookmarks,
        maxBookmarks: filters.maxBookmarks,
        minComments: filters.minComments,
        maxComments: filters.maxComments,
        sortColumn: filters.sortColumn,
        sortDirection: filters.sortDirection,
        page: filters.page,
      );
      final entities = (result['results'] as List)
          .map((m) => _mapToEntity(m as dynamic))
          .toList();
      dev.log(
        '[Repo SearchWithTotal] Result: ${entities.length} works, '
        'totalResults=${result['totalResults']}, pages=${result['pages']}',
        name: 'ao3.debug',
      );
      return Success({
        'results': entities,
        'totalResults': result['totalResults'],
        'pages': result['pages'],
      });
    } catch (e) {
      dev.log('[Repo SearchWithTotal] Error: $e', name: 'ao3.debug');
      return Failure(AppFailure('Search failed: $e'));
    }
  }

  @override
  Future<Result<List<SearchHistoryEntity>>> getSearchHistory() async {
    try {
      final histories = database.searchHistoryBox.values.toList();
      histories.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return Success(
        histories
            .map(
              (h) => SearchHistoryEntity(
                id: h.id,
                query: h.query,
                filters: h.filters,
                timestamp: h.timestamp,
                resultCount: h.resultCount,
              ),
            )
            .toList(),
      );
    } catch (e) {
      return Failure(AppFailure('Failed to get search history: $e'));
    }
  }

  @override
  Future<Result<void>> saveSearchHistory(SearchHistoryEntity history) async {
    try {
      await database.searchHistoryBox.put(
        history.id,
        SearchHistoryModel(
          id: history.id,
          query: history.query,
          filters: history.filters,
          timestamp: history.timestamp,
          resultCount: history.resultCount,
        ),
      );
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to save search history: $e'));
    }
  }

  @override
  Future<Result<void>> clearSearchHistory() async {
    try {
      await database.searchHistoryBox.clear();
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to clear search history: $e'));
    }
  }

  @override
  Future<Result<void>> deleteSearchHistory(String id) async {
    try {
      await database.searchHistoryBox.delete(id);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to delete search history entry: $e'));
    }
  }

  @override
  Future<Result<List<String>>> autocompleteFandom(String query) async {
    try {
      final results = await remoteDataSource.autocompleteFandom(query);
      return Success(results.map((m) => m['name'] ?? '').toList());
    } catch (e) {
      return Failure(AppFailure('Autocomplete failed: $e'));
    }
  }

  @override
  Future<Result<List<String>>> autocompleteTag(String query) async {
    try {
      final results = await remoteDataSource.autocompleteTags(query);
      return Success(results.map((m) => m['name'] ?? '').toList());
    } catch (e) {
      return Failure(AppFailure('Autocomplete failed: $e'));
    }
  }

  WorkEntity _mapToEntity(dynamic model) {
    return WorkEntity(
      id: model.id,
      title: model.title,
      authors: List<String>.from(model.authors ?? []),
      rating: model.rating,
      categories: List<String>.from(model.categories ?? []),
      warnings: List<String>.from(model.warnings ?? []),
      fandoms: List<String>.from(model.fandoms ?? []),
      relationships: List<String>.from(model.relationships ?? []),
      characters: List<String>.from(model.characters ?? []),
      tags: List<String>.from(model.tags ?? []),
      summary: model.summary,
      language: model.language,
      words: model.words ?? 0,
      hits: model.hits ?? 0,
      kudos: model.kudos ?? 0,
      comments: model.comments ?? 0,
      bookmarks: model.bookmarks ?? 0,
      nchapters: model.nchapters ?? 0,
      expectedChapters: model.expectedChapters,
      complete: model.complete ?? false,
      restricted: model.restricted ?? false,
      datePublished: model.datePublished,
      dateUpdated: model.dateUpdated,
      isBookmarked: model.isBookmarked ?? false,
      isSubscribed: model.isSubscribed ?? false,
    );
  }
}
