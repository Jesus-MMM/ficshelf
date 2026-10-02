import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../../domain/repositories/history_repository.dart';
import '../../data/repositories/history_repository_impl.dart';
import 'database_provider.dart';

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  final db = ref.read(databaseProvider);
  return HistoryRepositoryImpl(database: db);
});

final readingHistoryProvider = FutureProvider<List<ReadingHistoryEntity>>((
  ref,
) async {
  final result = await ref.read(historyRepositoryProvider).getReadingHistory();
  return result.when((history) => history, (error) => throw error);
});

final readingProgressProvider =
    FutureProvider.family<ReadingHistoryEntity?, int>((ref, workId) async {
      final result = await ref
          .read(historyRepositoryProvider)
          .getReadingProgress(workId);
      return result.when((progress) => progress, (error) => null);
    });

/// Historial agrupado por obra y ordenado por última lectura.
///
/// El historial guarda una entrada por obra y capítulo; Inicio necesita una
/// lista de "obras en curso" sin duplicados, así que el agrupado se hace una
/// vez aquí en lugar de en cada widget.
final continueReadingProvider = FutureProvider<List<ReadingHistoryEntity>>((
  ref,
) async {
  final result = await ref
      .read(historyRepositoryProvider)
      .getReadingHistory(limit: 100);
  final latestByWork = <int, ReadingHistoryEntity>{};

  result.when((history) {
    for (final entry in history) {
      final current = latestByWork[entry.workId];
      if (current == null || entry.lastReadAt.isAfter(current.lastReadAt)) {
        latestByWork[entry.workId] = entry;
      }
    }
  }, (error) {});

  final entries =
      latestByWork.values.where((entry) => !entry.completed).toList()
        ..sort((a, b) => b.lastReadAt.compareTo(a.lastReadAt));
  return entries;
});
