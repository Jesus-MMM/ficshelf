class WorkEntity {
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
  final bool isBookmarked;
  final bool isSubscribed;

  const WorkEntity({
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
    this.isBookmarked = false,
    this.isSubscribed = false,
  });

  String get status => complete ? 'Complete' : 'In Progress';
  double get completionPercentage => expectedChapters != null && expectedChapters! > 0
      ? nchapters / expectedChapters!
      : complete
          ? 1.0
          : 0.0;
}
