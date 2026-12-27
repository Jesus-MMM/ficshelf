import 'database_provider.dart';
import 'settings_provider.dart';
import 'work_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../../domain/entities/work_entity.dart';
import 'history_provider.dart';
import 'library_provider.dart';

/// Datos de la pantalla de inicio.
///
/// Se apoya en providers reales: favoritos, obras en curso (historial agrupado
/// por obra) e historial reciente. No inventa recomendaciones ni datos de
/// relleno cuando aún no hay nada guardado.
class HomeState {
  final List<WorkEntity> favorites;
  final List<ReadingHistoryEntity> continueReading;
  final List<ReadingHistoryEntity> recentHistory;

  const HomeState({
    this.favorites = const [],
    this.continueReading = const [],
    this.recentHistory = const [],
  });

  /// La pantalla está vacía: no hay nada guardado que enseñar.
  bool get isEmpty =>
      favorites.isEmpty && continueReading.isEmpty && recentHistory.isEmpty;
}

final homeProvider = FutureProvider<HomeState>((ref) async {
  final (favorites, continueReading, recentHistory) = await (
    ref.watch(favoritesProvider.future),
    ref.watch(continueReadingProvider.future),
    ref.watch(readingHistoryProvider.future),
  ).wait;

  return HomeState(
    favorites: favorites,
    continueReading: continueReading,
    recentHistory: recentHistory,
  );
});

/// Sugiere obras ya vistas en fichas, pendientes de leer y similares a favoritas.
final recommendationsProvider = FutureProvider<List<WorkEntity>>((ref) async {
  if (ref.watch(settingsProvider).valueOrNull?.smartRecommendations != true) {
    return [];
  }
  final home = await ref.watch(homeProvider.future);
  if (home.favorites.isEmpty) return [];
  final db = ref.watch(databaseProvider);
  final changes = db.worksBox.watch().listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  final favorites = home.favorites.map((w) => w.id).toSet();
  final seen = {...favorites, ...home.recentHistory.map((e) => e.workId)};
  final items = (await ref.read(workRepositoryProvider).getCachedWorks()).when(
    (w) => w,
    (_) => <WorkEntity>[],
  );
  final fandoms = <String>{};
  final tags = <String>{};
  final authors = <String>{};
  for (final item in items.where((w) => favorites.contains(w.id))) {
    fandoms.addAll(item.fandoms);
    tags.addAll(item.tags);
    authors.addAll(item.authors);
  }
  int score(WorkEntity w) =>
      w.fandoms.where(fandoms.contains).length * 3 +
      w.tags.where(tags.contains).length +
      w.authors.where(authors.contains).length * 5;
  final candidates =
      items.where((w) => !seen.contains(w.id) && score(w) > 0).toList()
        ..sort((a, b) => score(b).compareTo(score(a)));
  return candidates.take(8).toList();
});
