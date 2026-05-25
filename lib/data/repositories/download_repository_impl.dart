import 'package:uuid/uuid.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/download_entity.dart';
import '../../domain/repositories/download_repository.dart';
import '../datasources/remote/ao3_remote_datasource.dart';
import '../database/app_database.dart';
import '../models/download_model.dart';
import '../../core/errors/exceptions.dart';

class DownloadRepositoryImpl implements DownloadRepository {
  final Ao3RemoteDataSource remoteDataSource;
  final AppDatabase database;

  DownloadRepositoryImpl({
    required this.remoteDataSource,
    required this.database,
  });

  @override
  Future<Result<void>> downloadWork(int workId) async {
    try {
      final id = const Uuid().v4();
      await database.downloadsBox.put(
        id,
        DownloadModel(
          id: id,
          workId: workId,
          status: DownloadStatus.downloading,
        ),
      );
      try {
        final data = await remoteDataSource.downloadWorkFile(workId);
        final dir = await getApplicationDocumentsDirectory();
        final filePath = '${dir.path}/downloads/$workId.pdf';
        final file = File(filePath);
        await file.create(recursive: true);
        await file.writeAsBytes(data);
        await database.downloadsBox.put(
          id,
          DownloadModel(
            id: id,
            workId: workId,
            status: DownloadStatus.completed,
            progress: 1.0,
            filePath: filePath,
            downloadedChapters: 1,
            totalChapters: 1,
            completedAt: DateTime.now(),
          ),
        );
      } catch (e) {
        await database.downloadsBox.put(
          id,
          DownloadModel(
            id: id,
            workId: workId,
            status: DownloadStatus.failed,
          ),
        );
        rethrow;
      }
      return const Success(null);
    } on DownloadException catch (e) {
      return Failure(AppFailure(e.message, code: e.code));
    } catch (e) {
      return Failure(AppFailure('Download failed: $e'));
    }
  }

  @override
  Future<Result<void>> downloadChapter(int workId, int chapterNumber) async {
    try {
      final chapter = await remoteDataSource.fetchChapter(workId, chapterNumber);
      final dir = await getApplicationDocumentsDirectory();
      final filePath = '${dir.path}/downloads/$workId/chapter_$chapterNumber.html';
      final file = File(filePath);
      await file.create(recursive: true);
      if (chapter.text != null) {
        await file.writeAsString(chapter.text!);
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Chapter download failed: $e'));
    }
  }

  @override
  Future<Result<List<DownloadEntity>>> getDownloads() async {
    try {
      final downloads = database.downloadsBox.values.toList();
      downloads.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return Success(downloads.map((d) => DownloadEntity(
        id: d.id,
        workId: d.workId,
        workTitle: d.workTitle,
        author: d.author,
        progress: d.progress,
        status: _mapStatus(d.status),
        filePath: d.filePath,
        downloadedChapters: d.downloadedChapters,
        totalChapters: d.totalChapters,
        createdAt: d.createdAt,
        completedAt: d.completedAt,
      )).toList());
    } catch (e) {
      return Failure(AppFailure('Failed to get downloads: $e'));
    }
  }

  @override
  Future<Result<DownloadEntity?>> getDownloadStatus(int workId) async {
    try {
      final download = database.downloadsBox.values
          .where((d) => d.workId == workId)
          .toList();
      if (download.isEmpty) return const Success(null);
      final d = download.first;
      return Success(DownloadEntity(
        id: d.id,
        workId: d.workId,
        workTitle: d.workTitle,
        author: d.author,
        progress: d.progress,
        status: _mapStatus(d.status),
        filePath: d.filePath,
        downloadedChapters: d.downloadedChapters,
        totalChapters: d.totalChapters,
        createdAt: d.createdAt,
        completedAt: d.completedAt,
      ));
    } catch (e) {
      return Failure(AppFailure('Failed to get download status: $e'));
    }
  }

  @override
  Future<Result<void>> deleteDownload(String downloadId) async {
    try {
      final download = database.downloadsBox.get(downloadId);
      if (download?.filePath != null) {
        final file = File(download!.filePath!);
        if (await file.exists()) {
          await file.delete();
        }
      }
      await database.downloadsBox.delete(downloadId);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to delete download: $e'));
    }
  }

  @override
  Future<Result<void>> cancelDownload(String downloadId) async {
    try {
      await database.downloadsBox.delete(downloadId);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to cancel download: $e'));
    }
  }

  @override
  Future<Result<void>> pauseDownload(String downloadId) async {
    try {
      final download = database.downloadsBox.get(downloadId);
      if (download != null) {
        await database.downloadsBox.put(
          downloadId,
          download.copyWith(status: DownloadStatus.paused),
        );
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to pause download: $e'));
    }
  }

  @override
  Future<Result<void>> resumeDownload(String downloadId) async {
    try {
      final download = database.downloadsBox.get(downloadId);
      if (download != null) {
        await database.downloadsBox.put(
          downloadId,
          download.copyWith(status: DownloadStatus.downloading),
        );
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to resume download: $e'));
    }
  }

  @override
  Future<Result<void>> clearCompleted() async {
    try {
      final keys = database.downloadsBox.keys.where((key) {
        final download = database.downloadsBox.get(key);
        return download?.status == DownloadStatus.completed;
      }).toList();
      for (final key in keys) {
        await database.downloadsBox.delete(key);
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to clear completed: $e'));
    }
  }

  DownloadStatusEntity _mapStatus(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.pending: return DownloadStatusEntity.pending;
      case DownloadStatus.downloading: return DownloadStatusEntity.downloading;
      case DownloadStatus.completed: return DownloadStatusEntity.completed;
      case DownloadStatus.failed: return DownloadStatusEntity.failed;
      case DownloadStatus.paused: return DownloadStatusEntity.paused;
    }
  }
}
