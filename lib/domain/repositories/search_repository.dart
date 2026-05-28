import '../../core/errors/result.dart';
import '../entities/work_entity.dart';
import '../entities/search_history_entity.dart';

class SearchFilters {
  final String? anyField;
  final String? title;
  final String? author;
  final String? fandoms;
  final String? characters;
  final String? relationships;
  final String? tags;
  final String? language;
  final int? rating;
  final bool? completionStatus;
  final int? minWords;
  final int? maxWords;
  final int? minHits;
  final int? maxHits;
  final int? minKudos;
  final int? maxKudos;
  final int? minBookmarks;
  final int? maxBookmarks;
  final int? minComments;
  final int? maxComments;
  final String sortColumn;
  final String sortDirection;
  final int page;

  const SearchFilters({
    this.anyField,
    this.title,
    this.author,
    this.fandoms,
    this.characters,
    this.relationships,
    this.tags,
    this.language,
    this.rating,
    this.completionStatus,
    this.minWords,
    this.maxWords,
    this.minHits,
    this.maxHits,
    this.minKudos,
    this.maxKudos,
    this.minBookmarks,
    this.maxBookmarks,
    this.minComments,
    this.maxComments,
    this.sortColumn = 'kudos_count',
    this.sortDirection = 'desc',
    this.page = 1,
  });

  SearchFilters copyWith({
    String? anyField,
    String? title,
    String? author,
    String? fandoms,
    String? characters,
    String? relationships,
    String? tags,
    String? language,
    int? rating,
    bool? completionStatus,
    int? minWords,
    int? maxWords,
    int? minHits,
    int? maxHits,
    int? minKudos,
    int? maxKudos,
    int? minBookmarks,
    int? maxBookmarks,
    int? minComments,
    int? maxComments,
    int? page,
    String? sortColumn,
    String? sortDirection,
  }) =>
      SearchFilters(
        anyField: anyField ?? this.anyField,
        title: title ?? this.title,
        author: author ?? this.author,
        fandoms: fandoms ?? this.fandoms,
        characters: characters ?? this.characters,
        relationships: relationships ?? this.relationships,
        tags: tags ?? this.tags,
        language: language ?? this.language,
        rating: rating ?? this.rating,
        completionStatus: completionStatus ?? this.completionStatus,
        minWords: minWords ?? this.minWords,
        maxWords: maxWords ?? this.maxWords,
        minHits: minHits ?? this.minHits,
        maxHits: maxHits ?? this.maxHits,
        minKudos: minKudos ?? this.minKudos,
        maxKudos: maxKudos ?? this.maxKudos,
        minBookmarks: minBookmarks ?? this.minBookmarks,
        maxBookmarks: maxBookmarks ?? this.maxBookmarks,
        minComments: minComments ?? this.minComments,
        maxComments: maxComments ?? this.maxComments,
        sortColumn: sortColumn ?? this.sortColumn,
        sortDirection: sortDirection ?? this.sortDirection,
        page: page ?? this.page,
      );
}

abstract class SearchRepository {
  Future<Result<List<WorkEntity>>> search(SearchFilters filters);
  Future<Result<Map<String, dynamic>>> searchWithTotal(SearchFilters filters);
  Future<Result<List<SearchHistoryEntity>>> getSearchHistory();
  Future<Result<void>> saveSearchHistory(SearchHistoryEntity history);
  Future<Result<void>> clearSearchHistory();
  Future<Result<List<String>>> autocompleteFandom(String query);
  Future<Result<List<String>>> autocompleteTag(String query);
}
