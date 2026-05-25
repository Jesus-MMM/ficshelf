class ReadingHistoryModel {
  final String id;
  final int workId;
  final String? workTitle;
  final int chapterNumber;
  final double scrollPosition;
  final DateTime lastReadAt;
  final bool completed;

  ReadingHistoryModel({
    required this.id,
    required this.workId,
    this.workTitle,
    this.chapterNumber = 1,
    this.scrollPosition = 0,
    DateTime? lastReadAt,
    this.completed = false,
  }) : lastReadAt = lastReadAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'workId': workId,
        'workTitle': workTitle,
        'chapterNumber': chapterNumber,
        'scrollPosition': scrollPosition,
        'lastReadAt': lastReadAt.toIso8601String(),
        'completed': completed,
      };

  factory ReadingHistoryModel.fromJson(Map<String, dynamic> json) => ReadingHistoryModel(
        id: json['id'] as String,
        workId: json['workId'] as int,
        workTitle: json['workTitle'] as String?,
        chapterNumber: json['chapterNumber'] as int? ?? 1,
        scrollPosition: (json['scrollPosition'] as num?)?.toDouble() ?? 0,
        lastReadAt: json['lastReadAt'] != null ? DateTime.parse(json['lastReadAt'] as String) : null,
        completed: json['completed'] as bool? ?? false,
      );

  ReadingHistoryModel copyWith({
    String? id,
    int? workId,
    String? workTitle,
    int? chapterNumber,
    double? scrollPosition,
    DateTime? lastReadAt,
    bool? completed,
  }) =>
      ReadingHistoryModel(
        id: id ?? this.id,
        workId: workId ?? this.workId,
        workTitle: workTitle ?? this.workTitle,
        chapterNumber: chapterNumber ?? this.chapterNumber,
        scrollPosition: scrollPosition ?? this.scrollPosition,
        lastReadAt: lastReadAt ?? this.lastReadAt,
        completed: completed ?? this.completed,
      );
}
