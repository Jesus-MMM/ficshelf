import '../database/app_database.dart';
import '../models/chapter_model.dart';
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

  final AppDatabase database;
  WorkRepositoryImpl({required this.remoteDataSource, required this.database});

  @override
  Future<Result<WorkEntity>> getWork(int workId) async {
    try {
      final cached = database.worksBox.get(workId);
      if (cached != null) return Success(_mapToEntity(cached));
      final model = await remoteDataSource.fetchWork(workId);
      await database.worksBox.put(workId, model);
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
        result.when((work) => results.add(work), (_) {});
      }
      return Success(results);
    } catch (e) {
      return Failure(AppFailure('Failed to get works: $e'));
    }
  }

  @override
  Future<Result<ChapterEntity>> getChapter(
    int workId,
    int chapterNumber,
  ) async {
    Dbg.log('TRACE repo: getChapter($workId, $chapterNumber) start');
    try {
      final key = AppDatabase.chapterKey(workId, chapterNumber);
      var model = await database.chaptersBox.get(key);
      if (model == null) {
        model = await remoteDataSource.fetchChapter(workId, chapterNumber);
        if (model.number != chapterNumber) {
          throw StateError('Unexpected chapter');
        }
        await database.storeChapter(model);
      }
      Dbg.log(
        'TRACE repo: getChapter got model, text len=${model.text?.length ?? 0}',
      );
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
        totalChapters:
            database.worksBox.get(workId)?.nchapters ?? model.totalChapters,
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
    return Success(database.worksBox.values.map(_mapToEntity).toList());
  }

  @override
  Future<Result<void>> cacheWork(WorkEntity work) async {
    await database.worksBox.put(
      work.id,
      WorkModel(
        id: work.id,
        title: work.title,
        authors: work.authors,
        rating: work.rating,
        categories: work.categories,
        warnings: work.warnings,
        fandoms: work.fandoms,
        relationships: work.relationships,
        characters: work.characters,
        tags: work.tags,
        summary: work.summary,
        language: work.language,
        words: work.words,
        hits: work.hits,
        kudos: work.kudos,
        comments: work.comments,
        bookmarks: work.bookmarks,
        nchapters: work.nchapters,
        expectedChapters: work.expectedChapters,
        complete: work.complete,
        restricted: work.restricted,
        datePublished: work.datePublished,
        dateUpdated: work.dateUpdated,
        isBookmarked: work.isBookmarked,
        isSubscribed: work.isSubscribed,
      ),
    );
    return const Success(null);
  }

  @override
  Future<Result<void>> cacheChapter(ChapterEntity chapter) async {
    await database.storeChapter(
      ChapterModel(
        id: chapter.id,
        workId: chapter.workId,
        number: chapter.number,
        title: chapter.title,
        text: chapter.text,
        summary: chapter.summary,
        startNotes: chapter.startNotes,
        endNotes: chapter.endNotes,
        words: chapter.words,
        url: chapter.url,
        loaded: chapter.loaded,
        totalChapters: chapter.totalChapters,
      ),
    );
    return const Success(null);
  }

  @override
  Future<Result<void>> removeFromCache(int workId) async {
    await database.removeWork(workId);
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
