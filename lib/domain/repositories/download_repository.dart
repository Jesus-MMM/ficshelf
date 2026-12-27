import '../../core/errors/result.dart';
import '../entities/download_entity.dart';

abstract class DownloadRepository {
  Future<Result<void>> downloadWork(int workId, {String? targetLanguage});
  Future<Result<void>> downloadChapter(int workId, int chapterNumber);
  Future<Result<List<DownloadEntity>>> getDownloads();
  Future<Result<DownloadEntity?>> getDownloadStatus(int workId);
  Future<Result<void>> deleteDownload(String downloadId);
  Future<Result<void>> cancelDownload(String downloadId);
  Future<Result<void>> pauseDownload(String downloadId);
  Future<Result<void>> resumeDownload(String downloadId);
  Future<Result<void>> clearCompleted();
}
