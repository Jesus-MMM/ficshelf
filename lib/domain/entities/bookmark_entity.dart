class BookmarkEntity {
  final String id;
  final int workId;
  final String? workTitle;
  final String? notes;
  final List<String> tags;
  final bool private;
  final bool recommend;
  final DateTime createdAt;

  const BookmarkEntity({
    required this.id,
    required this.workId,
    this.workTitle,
    this.notes,
    this.tags = const [],
    this.private = true,
    this.recommend = false,
    required this.createdAt,
  });
}
