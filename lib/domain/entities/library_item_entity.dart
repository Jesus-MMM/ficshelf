enum ShelfTypeEntity { favorites, readingList, custom, wantToRead, reading, completed, onHold, dropped }

class LibraryItemEntity {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;

  /// Si la obra está terminada. `null` significa desconocido.
  final bool? complete;
  final ShelfTypeEntity shelf;
  final List<String> customTags;
  final DateTime addedAt;
  final String? notes;

  const LibraryItemEntity({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
    this.complete,
    this.shelf = ShelfTypeEntity.readingList,
    this.customTags = const [],
    required this.addedAt,
    this.notes,
  });
}
