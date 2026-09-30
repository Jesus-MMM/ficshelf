import '../../core/errors/result.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/chapter_entity.dart';
import '../../domain/repositories/work_repository.dart';
import '../datasources/remote/ao3_remote_datasource.dart';
import '../models/work_model.dart';
import '../../core/errors/exceptions.dart';
import '../../core/utils/trace.dart';

class WorkRepositoryImpl implements WorkRepository {
  final Ao3RemoteDataSource remoteDataSource;

  WorkRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Result<WorkEntity>> getWork(int workId) async {
    try {
      final model = await remoteDataSource.fetchWork(workId);
      return Success(_mapToEntity(model));
    } on NetworkException catch (e) {
      return Failure(AppFailure(e.message, code: e.code));
    } on NotFoundException catch (e) {
      return Failure(AppFailure(e.message, code: e.code));
    } catch (e) {
      return Failure(AppFailure('Failed to get work: $e'));
    }
  }

  @override
  Future<Result<List<WorkEntity>>> getWorks(List<int> workIds) async {
    try {
      final results = <WorkEntity>[];
      for (final id in workIds) {
        final result = await getWork(id);
        result.when(
          (work) => results.add(work),
          (_) {},
        );
      }
      return Success(results);
    } catch (e) {
      return Failure(AppFailure('Failed to get works: $e'));
    }
  }

  @override
  Future<Result<ChapterEntity>> getChapter(int workId, int chapterNumber) async {
    Dbg.log('TRACE repo: getChapter($workId, $chapterNumber) start');
    try {
      final model = await remoteDataSource.fetchChapter(workId, chapterNumber);
      Dbg.log('TRACE repo: getChapter got model, text len=${model.text?.length ?? 0}');
      final entity = ChapterEntity(
        id: model.id,
        workId: model.workId,
        number: model.number,
        title: model.title,
        text: model.text,
        summary: model.summary,
        startNotes: model.startNotes,
        endNotes: model.endNotes,
        words: model.words,
        url: model.url,
        loaded: model.loaded,
        totalChapters: model.totalChapters,
      );
      Dbg.log('TRACE repo: getChapter OK total=${model.totalChapters}');
      return Success(entity);
    } catch (e, s) {
      // Este catch tragaba cualquier error en silencio: sin log, una
      // excepción aquí parecía "cargando eterno".
      Dbg.log('TRACE repo: getChapter FAILED: $e');
      Dbg.log('TRACE repo: stack=$s');
      return Failure(AppFailure('Failed to get chapter: $e'));
    }
  }

  @override
  Future<Result<List<WorkEntity>>> getCachedWorks() async {
    return Success([]);
  }

  @override
  Future<Result<void>> cacheWork(WorkEntity work) async {
    return const Success(null);
  }

  @override
  Future<Result<void>> cacheChapter(ChapterEntity chapter) async {
    return const Success(null);
  }

  @override
  Future<Result<void>> removeFromCache(int workId) async {
    return const Success(null);
  }

  WorkEntity _mapToEntity(WorkModel model) {
    return WorkEntity(
      id: model.id,
      title: model.title,
      authors: model.authors,
      rating: model.rating,
      categories: model.categories,
      warnings: model.warnings,
      fandoms: model.fandoms,
      relationships: model.relationships,
      characters: model.characters,
      tags: model.tags,
      summary: model.summary,
      language: model.language,
      words: model.words,
      hits: model.hits,
      kudos: model.kudos,
      comments: model.comments,
      bookmarks: model.bookmarks,
      nchapters: model.nchapters,
      expectedChapters: model.expectedChapters,
      complete: model.complete,
      restricted: model.restricted,
      datePublished: model.datePublished,
      dateUpdated: model.dateUpdated,
      isBookmarked: model.isBookmarked,
      isSubscribed: model.isSubscribed,
    );
  }
}
