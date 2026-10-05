enum ShelfType { favorites, readingList, custom, wantToRead, reading, completed, onHold, dropped }

class LibraryItem {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;

  /// Si la obra está terminada. `null` para filas escritas antes de que este
  /// campo existiera: no se sabe, y quien lea no debe afirmarlo.
  final bool? complete;
  final ShelfType shelf;
  final List<String> customTags;
  final DateTime addedAt;
  final String? notes;

  LibraryItem({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
    this.complete,
    this.shelf = ShelfType.readingList,
    this.customTags = const [],
    DateTime? addedAt,
    this.notes,
  }) : addedAt = addedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'workId': workId,
        'workTitle': workTitle,
        'author': author,
        'complete': complete,
        'shelf': shelf.name,
        'customTags': customTags,
        'addedAt': addedAt.toIso8601String(),
        'notes': notes,
      };

  factory LibraryItem.fromJson(Map<String, dynamic> json) => LibraryItem(
        id: json['id'] as String,
        workId: json['workId'] as int,
        workTitle: json['workTitle'] as String?,
        author: json['author'] as String?,
        complete: json['complete'] as bool?,
        shelf: ShelfType.values.firstWhere(
          (e) => e.name == json['shelf'],
          orElse: () => ShelfType.readingList,
        ),
        customTags: json['customTags'] != null ? List<String>.from(json['customTags'] as List) : [],
        addedAt: json['addedAt'] != null ? DateTime.parse(json['addedAt'] as String) : null,
        notes: json['notes'] as String?,
      );
}
