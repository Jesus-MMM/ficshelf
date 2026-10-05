import 'dart:convert';

class WorkModel {
  final int id;
  final String? title;
  final List<String> authors;
  final String? rating;
  final List<String> categories;
  final List<String> warnings;
  final List<String> fandoms;
  final List<String> relationships;
  final List<String> characters;
  final List<String> tags;
  final String? summary;
  final String? language;
  final int words;
  final int hits;
  final int kudos;
  final int comments;
  final int bookmarks;
  final int nchapters;
  final int? expectedChapters;
  final bool complete;
  final bool restricted;
  final DateTime? datePublished;
  final DateTime? dateUpdated;
  final String? coverUrl;
  final bool isBookmarked;
  final bool isSubscribed;
  final String? metadataJson;
  final DateTime cachedAt;

  WorkModel({
    required this.id,
    this.title,
    this.authors = const [],
    this.rating,
    this.categories = const [],
    this.warnings = const [],
    this.fandoms = const [],
    this.relationships = const [],
    this.characters = const [],
    this.tags = const [],
    this.summary,
    this.language,
    this.words = 0,
    this.hits = 0,
    this.kudos = 0,
    this.comments = 0,
    this.bookmarks = 0,
    this.nchapters = 0,
    this.expectedChapters,
    this.complete = false,
    this.restricted = false,
    this.datePublished,
    this.dateUpdated,
    this.coverUrl,
    this.isBookmarked = false,
    this.isSubscribed = false,
    this.metadataJson,
    DateTime? cachedAt,
  }) : cachedAt = cachedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'authors': authors,
        'rating': rating,
        'categories': categories,
        'warnings': warnings,
        'fandoms': fandoms,
        'relationships': relationships,
        'characters': characters,
        'tags': tags,
        'summary': summary,
        'language': language,
        'words': words,
        'hits': hits,
        'kudos': kudos,
        'comments': comments,
        'bookmarks': bookmarks,
        'nchapters': nchapters,
        'expectedChapters': expectedChapters,
        'complete': complete,
        'restricted': restricted,
        'datePublished': datePublished?.toIso8601String(),
        'dateUpdated': dateUpdated?.toIso8601String(),
        'coverUrl': coverUrl,
        'isBookmarked': isBookmarked,
        'isSubscribed': isSubscribed,
        'metadataJson': metadataJson,
        'cachedAt': cachedAt.toIso8601String(),
      };

  factory WorkModel.fromJson(Map<String, dynamic> json) => WorkModel(
        id: json['id'] as int,
        title: json['title'] as String?,
        authors: _parseStringList(json['authors']),
        rating: json['rating'] as String?,
        categories: _parseStringList(json['categories']),
        warnings: _parseStringList(json['warnings']),
        fandoms: _parseStringList(json['fandoms']),
        relationships: _parseStringList(json['relationships']),
        characters: _parseStringList(json['characters']),
        tags: _parseStringList(json['tags']),
        summary: json['summary'] as String?,
        language: json['language'] as String?,
        words: json['words'] as int? ?? 0,
        hits: json['hits'] as int? ?? 0,
        kudos: json['kudos'] as int? ?? 0,
        comments: json['comments'] as int? ?? 0,
        bookmarks: json['bookmarks'] as int? ?? 0,
        nchapters: json['nchapters'] as int? ?? 0,
        expectedChapters: json['expectedChapters'] as int?,
        complete: json['complete'] as bool? ?? false,
        restricted: json['restricted'] as bool? ?? false,
        datePublished: json['datePublished'] != null ? DateTime.parse(json['datePublished'] as String) : null,
        dateUpdated: json['dateUpdated'] != null ? DateTime.parse(json['dateUpdated'] as String) : null,
        coverUrl: json['coverUrl'] as String?,
        isBookmarked: json['isBookmarked'] as bool? ?? false,
        isSubscribed: json['isSubscribed'] as bool? ?? false,
        metadataJson: json['metadataJson'] as String?,
        cachedAt: json['cachedAt'] != null
            ? DateTime.parse(json['cachedAt'] as String)
            : null,
      );

  static List<String> _parseStringList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value.cast<String>();
    if (value is String) {
      if (value.startsWith('[')) {
        return (jsonDecode(value) as List).cast<String>();
      }
      return value.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    return [];
  }

  WorkModel copyWith({
    int? id,
    String? title,
    List<String>? authors,
    String? rating,
    List<String>? categories,
    List<String>? warnings,
    List<String>? fandoms,
    List<String>? relationships,
    List<String>? characters,
    List<String>? tags,
    String? summary,
    String? language,
    int? words,
    int? hits,
    int? kudos,
    int? comments,
    int? bookmarks,
    int? nchapters,
    int? expectedChapters,
    bool? complete,
    bool? restricted,
    DateTime? datePublished,
    DateTime? dateUpdated,
    String? coverUrl,
    bool? isBookmarked,
    bool? isSubscribed,
    String? metadataJson,
    DateTime? cachedAt,
  }) =>
      WorkModel(
        id: id ?? this.id,
        title: title ?? this.title,
        authors: authors ?? this.authors,
        rating: rating ?? this.rating,
        categories: categories ?? this.categories,
        warnings: warnings ?? this.warnings,
        fandoms: fandoms ?? this.fandoms,
        relationships: relationships ?? this.relationships,
        characters: characters ?? this.characters,
        tags: tags ?? this.tags,
        summary: summary ?? this.summary,
        language: language ?? this.language,
        words: words ?? this.words,
        hits: hits ?? this.hits,
        kudos: kudos ?? this.kudos,
        comments: comments ?? this.comments,
        bookmarks: bookmarks ?? this.bookmarks,
        nchapters: nchapters ?? this.nchapters,
        expectedChapters: expectedChapters ?? this.expectedChapters,
        complete: complete ?? this.complete,
        restricted: restricted ?? this.restricted,
        datePublished: datePublished ?? this.datePublished,
        dateUpdated: dateUpdated ?? this.dateUpdated,
        coverUrl: coverUrl ?? this.coverUrl,
        isBookmarked: isBookmarked ?? this.isBookmarked,
        isSubscribed: isSubscribed ?? this.isSubscribed,
        metadataJson: metadataJson ?? this.metadataJson,
        cachedAt: cachedAt ?? this.cachedAt,
      );
}
