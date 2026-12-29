enum DownloadStatusEntity { pending, downloading, completed, failed, paused }

class DownloadEntity {
  final String id;
  final int workId;
  final String? workTitle;
  final String? author;
  final String? targetLanguage;
  final String? failureReason;
  final double progress;
  final DownloadStatusEntity status;
  final String? filePath;
  final int downloadedChapters;
  final int totalChapters;
  final DateTime createdAt;
  final DateTime? completedAt;

  const DownloadEntity({
    required this.id,
    required this.workId,
    this.workTitle,
    this.author,
    this.targetLanguage,
    this.failureReason,
    this.progress = 0,
    this.status = DownloadStatusEntity.pending,
    this.filePath,
    this.downloadedChapters = 0,
    this.totalChapters = 1,
    required this.createdAt,
    this.completedAt,
  });
}
