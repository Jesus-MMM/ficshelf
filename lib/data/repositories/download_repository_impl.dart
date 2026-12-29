import '../../domain/entities/translation_entity.dart';
import '../datasources/remote/translation_remote_datasource.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:io';

import '../../core/errors/result.dart';
import '../../core/errors/exceptions.dart';
import '../../domain/entities/download_entity.dart';
import '../../domain/repositories/download_repository.dart';
import '../datasources/remote/ao3_remote_datasource.dart';
import '../database/app_database.dart';
import '../models/download_model.dart';

class DownloadRepositoryImpl implements DownloadRepository {
  final Ao3RemoteDataSource remoteDataSource;
  final AppDatabase database;

  DownloadRepositoryImpl({
    required this.remoteDataSource,
    required this.database,
    this.hasWifi,
    this.configFor,
    this.translator,
  });
  final Future<bool> Function()? hasWifi;
  final Future<TranslationConfig> Function(String)? configFor;
  final TranslationRemoteDataSource? translator;
  final _jobs = <String, Object>{};
  Future<void> _queue = Future.value();

  Future<bool> _allowed() async {
    if (!(database.settingsBox.get('app_settings')?.wifiOnlyDownload ?? true)) {
      return true;
    }
    if (hasWifi != null) return hasWifi!();
    return (await Connectivity().checkConnectivity()).contains(
      ConnectivityResult.wifi,
    );
  }

  @override
  Future<Result<void>> downloadWork(
    int workId, {
    String? targetLanguage,
  }) async {
    final id = AppDatabase.downloadKey(workId, targetLanguage);
    if (_jobs.containsKey(id)) {
      return const Failure(AppFailure('Already downloading'));
    }

    final token = Object();
    _jobs[id] = token;
    final box = database.downloadsBox;
    final work = database.worksBox.get(workId);
    var item =
        (box.get(id) ??
                DownloadModel(
                  id: id,
                  workId: workId,
                  targetLanguage: targetLanguage,
                  workTitle: work?.title,
                  author: work?.authors.firstOrNull,
                ))
            .copyWith(status: DownloadStatus.pending);
    bool active() => _jobs[id] == token && box.containsKey(id);
    try {
      await box.put(id, item);
      if (!active()) return const Success(null);
      final job = _queue.then((_) async {
        if (!active()) return;
        if (!await _allowed()) throw StateError('Wi-Fi required');
        final config = targetLanguage == null
            ? null
            : await configFor!(targetLanguage);
        if (!active()) return;
        final service =
            translator ??
            TranslationRemoteDataSource(
              beforeBatch: () async {
                if (!active() || !await _allowed() || !active()) {
                  throw StateError('Download interrupted');
                }
              },
            );
        final details = work ?? await remoteDataSource.fetchWork(workId);
        if (!active()) return;
        await database.worksBox.put(workId, details);
        final count = details.nchapters;
        if (count < 1) throw StateError('Missing chapter count');
        item = item.copyWith(
          workTitle: details.title,
          author: details.authors.firstOrNull,
          totalChapters: count,
          status: DownloadStatus.downloading,
        );
        if (!active()) return;
        await box.put(id, item);
        for (var n = 1; n <= count; n++) {
          if (!active()) return;
          final key = AppDatabase.chapterKey(workId, n);
          if (!database.chaptersBox.containsKey(key)) {
            if (!await _allowed()) throw StateError('Wi-Fi required');
            if (!active()) return;
            final chapter = await remoteDataSource.fetchChapter(workId, n);
            if (!active()) return;
            if (chapter.number != n) throw StateError('Wrong chapter');
            await database.storeChapter(chapter);
            if (n < count) {
              await Future<void>.delayed(const Duration(seconds: 2));
            }
          }
          if (!active()) return;
          final editionKey = '$id:$n';
          if (config != null &&
              !database.translations.containsKey(editionKey)) {
            final chapter = await database.chaptersBox.get(key);
            if (!active()) return;
            final translated = await service.translateChapter(
              chapterNumber: n,
              html: chapter!.text!,
              config: config,
            );
            if (!active()) return;
            if (translated.html.trim().isEmpty) {
              throw StateError('Empty translation');
            }
            await database.translations.put(editionKey, {
              'html': translated.html,
              'source': translated.sourceLanguage,
              'provider': translated.provider.name,
            });
            if (!active()) return;
          }
          item = item.copyWith(
            downloadedChapters: n,
            progress: n / count,
            status: n == count
                ? DownloadStatus.completed
                : DownloadStatus.downloading,
            completedAt: n == count ? DateTime.now() : null,
          );
          await box.put(id, item);
        }
      });
      _queue = job.catchError((Object _) {});
      await job;
      return const Success(null);
    } catch (error) {
      if (active()) {
        final reason = switch (error) {
          AppException e => e.message,
          FormatException() => 'Incomplete translation from the provider.',
          StateError e => e.message,
          FileSystemException() =>
            'Could not save the download. Check storage.',
          _ => 'Could not download this chapter. Retry to resume.',
        };
        await box.put(
          id,
          item.copyWith(status: DownloadStatus.failed, failureReason: reason),
        );
      }
      return Failure(AppFailure('Download failed: $error'));
    } finally {
      if (_jobs[id] == token) _jobs.remove(id);
    }
  }

  @override
  Future<Result<void>> downloadChapter(int workId, int chapterNumber) async {
    try {
      if (!await _allowed()) return const Failure(AppFailure('Wi-Fi required'));
      final chapter = await remoteDataSource.fetchChapter(
        workId,
        chapterNumber,
      );
      if (chapter.number != chapterNumber) throw StateError('Wrong chapter');
      await database.storeChapter(chapter);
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
      return Success(
        downloads
            .map(
              (d) => DownloadEntity(
                id: d.id,
                workId: d.workId,
                workTitle: d.workTitle,
                author: d.author,
                targetLanguage: d.targetLanguage,
                failureReason: d.failureReason,
                progress: d.progress,
                status: _mapStatus(d.status),
                filePath: d.filePath,
                downloadedChapters: d.downloadedChapters,
                totalChapters: d.totalChapters,
                createdAt: d.createdAt,
                completedAt: d.completedAt,
              ),
            )
            .toList(),
      );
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
      return Success(
        DownloadEntity(
          id: d.id,
          workId: d.workId,
          workTitle: d.workTitle,
          author: d.author,
          targetLanguage: d.targetLanguage,
          failureReason: d.failureReason,
          progress: d.progress,
          status: _mapStatus(d.status),
          filePath: d.filePath,
          downloadedChapters: d.downloadedChapters,
          totalChapters: d.totalChapters,
          createdAt: d.createdAt,
          completedAt: d.completedAt,
        ),
      );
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
      if (download != null &&
          (downloadId == 'work:${download.workId}' ||
              download.targetLanguage != null)) {
        _jobs.remove(downloadId);
        await database.removeEdition(downloadId);
        await database.downloadsBox.delete(downloadId);
        await database.removeWork(download.workId);
      } else {
        await database.downloadsBox.delete(downloadId);
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to delete download: $e'));
    }
  }

  @override
  Future<Result<void>> cancelDownload(String downloadId) async {
    final item = database.downloadsBox.get(downloadId);
    if (item != null) _jobs.remove(downloadId);
    await database.removeEdition(downloadId);
    await database.downloadsBox.delete(downloadId);
    return const Success(null);
  }

  @override
  Future<Result<void>> pauseDownload(String downloadId) async {
    final item = database.downloadsBox.get(downloadId);
    if (item == null) return const Failure(AppFailure('Missing download'));
    _jobs.remove(downloadId);
    await database.downloadsBox.put(
      downloadId,
      item.copyWith(status: DownloadStatus.paused),
    );
    return const Success(null);
  }

  @override
  Future<Result<void>> resumeDownload(String downloadId) async {
    final item = database.downloadsBox.get(downloadId);
    if (item == null) return const Failure(AppFailure('Missing download'));
    return downloadWork(item.workId, targetLanguage: item.targetLanguage);
  }

  @override
  Future<Result<void>> clearCompleted() async {
    try {
      final keys = database.downloadsBox.keys.where((key) {
        final download = database.downloadsBox.get(key);
        return download?.status == DownloadStatus.completed;
      }).toList();
      for (final key in keys) {
        final result = await deleteDownload(key as String);
        if (result is Failure<void>) return result;
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to clear completed: $e'));
    }
  }

  DownloadStatusEntity _mapStatus(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.pending:
        return DownloadStatusEntity.pending;
      case DownloadStatus.downloading:
        return DownloadStatusEntity.downloading;
      case DownloadStatus.completed:
        return DownloadStatusEntity.completed;
      case DownloadStatus.failed:
        return DownloadStatusEntity.failed;
      case DownloadStatus.paused:
        return DownloadStatusEntity.paused;
    }
  }
}
