import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../../domain/repositories/history_repository.dart';
import '../../data/repositories/history_repository_impl.dart';
import 'database_provider.dart';

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  final db = ref.read(databaseProvider);
  return HistoryRepositoryImpl(database: db);
});

final readingHistoryProvider = FutureProvider<List<ReadingHistoryEntity>>((ref) async {
  final repo = ref.read(historyRepositoryProvider);
  final result = await repo.getReadingHistory();
  return result.when(
    (history) => history,
    (error) => throw error,
  );
});

final readingProgressProvider = FutureProvider.family<ReadingHistoryEntity?, int>(
  (ref, workId) async {
    final repo = ref.read(historyRepositoryProvider);
    final result = await repo.getReadingProgress(workId);
    return result.when(
      (progress) => progress,
      (error) => null,
    );
  },
);
