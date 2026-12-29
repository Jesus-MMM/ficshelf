enum DownloadStatus { pending, downloading, completed, failed, paused }

class DownloadModel {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;
  final String? targetLanguage;
  final String? failureReason;
  final double progress;
  final DownloadStatus status;
  final String? filePath;
  final int downloadedChapters;
  final int totalChapters;
  final DateTime createdAt;
  final DateTime? completedAt;

  DownloadModel({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
    this.targetLanguage,
    this.failureReason,
    this.progress = 0,
    this.status = DownloadStatus.pending,
    this.filePath,
    this.downloadedChapters = 0,
    this.totalChapters = 1,
    DateTime? createdAt,
    this.completedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'workId': workId,
    'workTitle': workTitle,
    'author': author,
    'targetLanguage': targetLanguage,
    'failureReason': failureReason,
    'progress': progress,
    'status': status.name,
    'filePath': filePath,
    'downloadedChapters': downloadedChapters,
    'totalChapters': totalChapters,
    'createdAt': createdAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
  };

  factory DownloadModel.fromJson(Map<String, dynamic> json) => DownloadModel(
    id: json['id'] as String,
    workId: json['workId'] as int,
    workTitle: json['workTitle'] as String?,
    author: json['author'] as String?,
    targetLanguage: json['targetLanguage'] as String?,
    failureReason: json['failureReason'] as String?,
    progress: (json['progress'] as num?)?.toDouble() ?? 0,
    status: DownloadStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => DownloadStatus.pending,
    ),
    filePath: json['filePath'] as String?,
    downloadedChapters: json['downloadedChapters'] as int? ?? 0,
    totalChapters: json['totalChapters'] as int? ?? 1,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'] as String)
        : null,
    completedAt: json['completedAt'] != null
        ? DateTime.parse(json['completedAt'] as String)
        : null,
  );

  DownloadModel copyWith({
    String? id,
    int? workId,
    String? workTitle,
    String? author,
    double? progress,
    DownloadStatus? status,
    String? failureReason,
    String? filePath,
    int? downloadedChapters,
    int? totalChapters,
    DateTime? createdAt,
    DateTime? completedAt,
  }) => DownloadModel(
    id: id ?? this.id,
    workId: workId ?? this.workId,
    workTitle: workTitle ?? this.workTitle,
    author: author ?? this.author,
    targetLanguage: targetLanguage,
    failureReason: (status ?? this.status) == DownloadStatus.failed
        ? failureReason ?? this.failureReason
        : null,
    progress: progress ?? this.progress,
    status: status ?? this.status,
    filePath: filePath ?? this.filePath,
    downloadedChapters: downloadedChapters ?? this.downloadedChapters,
    totalChapters: totalChapters ?? this.totalChapters,
    createdAt: createdAt ?? this.createdAt,
    completedAt: completedAt ?? this.completedAt,
  );
}
