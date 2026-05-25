class ChapterEntity {
  final int? id;
  final int workId;
  final int number;
  final String? title;
  final String? text;
  final String? summary;
  final String? startNotes;
  final String? endNotes;
  final int words;
  final String? url;
  final bool loaded;

  const ChapterEntity({
    this.id,
    required this.workId,
    required this.number,
    this.title,
    this.text,
    this.summary,
    this.startNotes,
    this.endNotes,
    this.words = 0,
    this.url,
    this.loaded = false,
  });
}
