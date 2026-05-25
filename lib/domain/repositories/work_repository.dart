import '../../core/errors/result.dart';
import '../entities/work_entity.dart';
import '../entities/chapter_entity.dart';

abstract class WorkRepository {
  Future<Result<WorkEntity>> getWork(int workId);
  Future<Result<List<WorkEntity>>> getWorks(List<int> workIds);
  Future<Result<ChapterEntity>> getChapter(int workId, int chapterNumber);
  Future<Result<List<WorkEntity>>> getCachedWorks();
  Future<Result<void>> cacheWork(WorkEntity work);
  Future<Result<void>> cacheChapter(ChapterEntity chapter);
  Future<Result<void>> removeFromCache(int workId);
}
