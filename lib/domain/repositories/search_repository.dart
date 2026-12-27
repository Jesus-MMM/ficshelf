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
  final String? excludedTags;
  final int? category;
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
    this.excludedTags,
    this.category,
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
    this.sortColumn = '_score',
    this.sortDirection = 'desc',
    this.page = 1,
  });

  static const categories = {
    116: 'F/F',
    11: 'F/M',
    21: 'Gen',
    23: 'M/M',
    2246: 'Multi',
    24: 'Other',
  };
  Map<String, String> get advanced => {
    'Title': ?title,
    'Author': ?author,
    'Fandom': ?fandoms,
    'Characters': ?characters,
    'Relationships': ?relationships,
    'Tags': ?tags,
    'Exclude tags': ?excludedTags,
    'Language': ?language,
    if (category != null) 'Category': categories[category] ?? '$category',
  }..removeWhere((k, v) => v.isEmpty);
  Map<String, dynamic> toMap() => {
    'anyField': anyField,
    'title': title,
    'author': author,
    'fandoms': fandoms,
    'characters': characters,
    'relationships': relationships,
    'excludedTags': excludedTags,
    'category': category,
    'tags': tags,
    'language': language,
    'rating': rating,
    'completionStatus': completionStatus,
    'minWords': minWords,
    'maxWords': maxWords,
    'minHits': minHits,
    'maxHits': maxHits,
    'minKudos': minKudos,
    'maxKudos': maxKudos,
    'minBookmarks': minBookmarks,
    'maxBookmarks': maxBookmarks,
    'minComments': minComments,
    'maxComments': maxComments,
    'sortColumn': sortColumn,
    'sortDirection': sortDirection,
  };
  factory SearchFilters.fromMap(Map map) => SearchFilters(
    anyField: map['anyField'] as String?,
    title: map['title'] as String?,
    author: map['author'] as String?,
    fandoms: map['fandoms'] as String?,
    characters: map['characters'] as String?,
    relationships: map['relationships'] as String?,
    excludedTags: map['excludedTags'] as String?,
    category: map['category'] as int?,
    tags: map['tags'] as String?,
    language: map['language'] as String?,
    rating: map['rating'] as int?,
    completionStatus: map['completionStatus'] as bool?,
    minWords: map['minWords'] as int?,
    maxWords: map['maxWords'] as int?,
    minHits: map['minHits'] as int?,
    maxHits: map['maxHits'] as int?,
    minKudos: map['minKudos'] as int?,
    maxKudos: map['maxKudos'] as int?,
    minBookmarks: map['minBookmarks'] as int?,
    maxBookmarks: map['maxBookmarks'] as int?,
    minComments: map['minComments'] as int?,
    maxComments: map['maxComments'] as int?,
    sortColumn: map['sortColumn'] as String,
    sortDirection: map['sortDirection'] as String,
  );

  SearchFilters copyWith({
    String? anyField,
    String? title,
    String? author,
    String? fandoms,
    String? characters,
    String? relationships,
    String? excludedTags,
    int? category,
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
  }) => SearchFilters(
    anyField: anyField ?? this.anyField,
    title: title ?? this.title,
    author: author ?? this.author,
    fandoms: fandoms ?? this.fandoms,
    characters: characters ?? this.characters,
    relationships: relationships ?? this.relationships,
    excludedTags: excludedTags ?? this.excludedTags,
    category: category ?? this.category,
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
  Future<Result<void>> deleteSearchHistory(String id);
  Future<Result<List<String>>> autocompleteFandom(String query);
  Future<Result<List<String>>> autocompleteTag(String query);
}
