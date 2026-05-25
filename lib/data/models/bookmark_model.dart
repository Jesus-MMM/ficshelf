class BookmarkModel {
  final String id;
  final int workId;
  final String? workTitle;
  final String? notes;
  final List<String> tags;
  final bool private;
  final bool recommend;
  final DateTime createdAt;

  BookmarkModel({
    required this.id,
    required this.workId,
    this.workTitle,
    this.notes,
    this.tags = const [],
    this.private = true,
    this.recommend = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'workId': workId,
        'workTitle': workTitle,
        'notes': notes,
        'tags': tags,
        'private': private,
        'recommend': recommend,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BookmarkModel.fromJson(Map<String, dynamic> json) => BookmarkModel(
        id: json['id'] as String,
        workId: json['workId'] as int,
        workTitle: json['workTitle'] as String?,
        notes: json['notes'] as String?,
        tags: json['tags'] != null ? List<String>.from(json['tags'] as List) : [],
        private: json['private'] as bool? ?? true,
        recommend: json['recommend'] as bool? ?? false,
        createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt'] as String) : null,
      );
}
