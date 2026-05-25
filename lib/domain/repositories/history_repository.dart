import '../../core/errors/result.dart';
import '../entities/reading_history_entity.dart';

abstract class HistoryRepository {
  Future<Result<List<ReadingHistoryEntity>>> getReadingHistory({int limit = 50});
  Future<Result<void>> saveReadingProgress(ReadingHistoryEntity history);
  Future<Result<ReadingHistoryEntity?>> getReadingProgress(int workId);
  Future<Result<void>> clearReadingHistory();
  Future<Result<void>> deleteReadingEntry(String id);
}
