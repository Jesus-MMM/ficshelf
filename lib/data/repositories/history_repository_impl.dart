import '../../core/errors/result.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../../domain/repositories/history_repository.dart';
import '../database/app_database.dart';
import '../models/reading_history_model.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  final AppDatabase database;

  HistoryRepositoryImpl({required this.database});

  @override
  Future<Result<List<ReadingHistoryEntity>>> getReadingHistory({
    int limit = 50,
  }) async {
    try {
      var histories = database.readingHistoryBox.values.toList();
      histories.sort((a, b) => b.lastReadAt.compareTo(a.lastReadAt));
      if (limit > 0 && histories.length > limit) {
        histories = histories.take(limit).toList();
      }
      return Success(
        histories
            .map(
              (h) => ReadingHistoryEntity(
                id: h.id,
                workId: h.workId,
                workTitle: h.workTitle,
                chapterNumber: h.chapterNumber,
                scrollPosition: h.scrollPosition,
                lastReadAt: h.lastReadAt,
                completed: h.completed,
              ),
            )
            .toList(),
      );
    } catch (e) {
      return Failure(AppFailure('Failed to get reading history: $e'));
    }
  }

  @override
  Future<Result<void>> saveReadingProgress(ReadingHistoryEntity history) async {
    try {
      await database.readingHistoryBox.put(
        history.id,
        ReadingHistoryModel(
          id: history.id,
          workId: history.workId,
          workTitle: history.workTitle,
          chapterNumber: history.chapterNumber,
          scrollPosition: history.scrollPosition,
          lastReadAt: history.lastReadAt,
          completed: history.completed,
        ),
      );
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to save reading progress: $e'));
    }
  }

  @override
  Future<Result<ReadingHistoryEntity?>> getReadingProgress(int workId) async {
    try {
      ReadingHistoryModel? h;
      for (final item in database.readingHistoryBox.values) {
        if (item.workId == workId &&
            (h == null || item.lastReadAt.isAfter(h.lastReadAt))) {
          h = item;
        }
      }
      if (h == null) return const Success(null);
      return Success(
        ReadingHistoryEntity(
          id: h.id,
          workId: h.workId,
          workTitle: h.workTitle,
          chapterNumber: h.chapterNumber,
          scrollPosition: h.scrollPosition,
          lastReadAt: h.lastReadAt,
          completed: h.completed,
        ),
      );
    } catch (e) {
      return Failure(AppFailure('Failed to get reading progress: $e'));
    }
  }

  @override
  Future<Result<void>> clearReadingHistory() async {
    try {
      await database.readingHistoryBox.clear();
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to clear reading history: $e'));
    }
  }

  @override
  Future<Result<void>> deleteReadingEntry(String id) async {
    try {
      await database.readingHistoryBox.delete(id);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to delete reading entry: $e'));
    }
  }
}
