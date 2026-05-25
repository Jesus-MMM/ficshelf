enum ShelfTypeEntity { favorites, readingList, custom, wantToRead, reading, completed, onHold, dropped }

class LibraryItemEntity {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;
  final ShelfTypeEntity shelf;
  final List<String> customTags;
  final DateTime addedAt;
  final String? notes;

  const LibraryItemEntity({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
    this.shelf = ShelfTypeEntity.readingList,
    this.customTags = const [],
    required this.addedAt,
    this.notes,
  });
}
