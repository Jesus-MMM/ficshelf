enum ShelfType { favorites, readingList, custom, wantToRead, reading, completed, onHold, dropped }

class LibraryItem {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;
  final ShelfType shelf;
  final List<String> customTags;
  final DateTime addedAt;
  final String? notes;

  LibraryItem({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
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
        shelf: ShelfType.values.firstWhere(
          (e) => e.name == json['shelf'],
          orElse: () => ShelfType.readingList,
        ),
        customTags: json['customTags'] != null ? List<String>.from(json['customTags'] as List) : [],
        addedAt: json['addedAt'] != null ? DateTime.parse(json['addedAt'] as String) : null,
        notes: json['notes'] as String?,
      );
}
