import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/chapter_entity.dart';
import '../../domain/repositories/work_repository.dart';
import '../../data/repositories/work_repository_impl.dart';
import 'database_provider.dart';

final workRepositoryProvider = Provider<WorkRepository>((ref) {
  final remote = ref.read(ao3RemoteDataSourceProvider);
  return WorkRepositoryImpl(
    remoteDataSource: remote,
    database: ref.read(databaseProvider),
  );
});

final workDetailsProvider = FutureProvider.family<WorkEntity, int>((
  ref,
  workId,
) async {
  final repo = ref.read(workRepositoryProvider);
  final result = await repo.getWork(workId);
  return result.when((work) => work, (error) => throw error);
});

final chapterProvider =
    FutureProvider.family<ChapterEntity, ({int workId, int chapterNumber})>((
      ref,
      params,
    ) async {
      final repo = ref.read(workRepositoryProvider);
      final result = await repo.getChapter(params.workId, params.chapterNumber);
      return result.when((chapter) => chapter, (error) => throw error);
    });
