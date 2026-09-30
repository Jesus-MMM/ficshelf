class ChapterModel {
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

  /// Total de capítulos de la obra si se conociera al descargar este capítulo
  /// (del selector de capítulos de la página). Null = desconocido.
  final int? totalChapters;

  ChapterModel({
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
    this.totalChapters,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'workId': workId,
        'number': number,
        'title': title,
        'text': text,
        'summary': summary,
        'startNotes': startNotes,
        'endNotes': endNotes,
        'words': words,
        'url': url,
        'loaded': loaded,
        'totalChapters': totalChapters,
      };

  factory ChapterModel.fromJson(Map<String, dynamic> json) => ChapterModel(
        id: json['id'] as int?,
        workId: json['workId'] as int,
        number: json['number'] as int,
        title: json['title'] as String?,
        text: json['text'] as String?,
        summary: json['summary'] as String?,
        startNotes: json['startNotes'] as String?,
        endNotes: json['endNotes'] as String?,
        words: json['words'] as int? ?? 0,
        url: json['url'] as String?,
        loaded: json['loaded'] as bool? ?? false,
        totalChapters: json['totalChapters'] as int?,
      );

  ChapterModel copyWith({
    int? id,
    int? workId,
    int? number,
    String? title,
    String? text,
    String? summary,
    String? startNotes,
    String? endNotes,
    int? words,
    String? url,
    bool? loaded,
    int? totalChapters,
  }) =>
      ChapterModel(
        id: id ?? this.id,
        workId: workId ?? this.workId,
        number: number ?? this.number,
        title: title ?? this.title,
        text: text ?? this.text,
        summary: summary ?? this.summary,
        startNotes: startNotes ?? this.startNotes,
        endNotes: endNotes ?? this.endNotes,
        words: words ?? this.words,
        url: url ?? this.url,
        loaded: loaded ?? this.loaded,
        totalChapters: totalChapters ?? this.totalChapters,
      );
}
