class ReadingHistoryEntity {
  final String id;
  final int workId;
  final String? workTitle;
  final int chapterNumber;
  final double scrollPosition;
  final DateTime lastReadAt;
  final bool completed;

  const ReadingHistoryEntity({
    required this.id,
    required this.workId,
    this.workTitle,
    this.chapterNumber = 1,
    this.scrollPosition = 0,
    required this.lastReadAt,
    this.completed = false,
  });
}
