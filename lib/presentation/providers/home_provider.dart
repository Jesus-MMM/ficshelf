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
  final favorites = await ref.watch(favoritesProvider.future);
  final continueReading = await ref.watch(continueReadingProvider.future);
  final recentHistory = await ref.watch(readingHistoryProvider.future);

  return HomeState(
    favorites: favorites,
    continueReading: continueReading,
    recentHistory: recentHistory,
  );
});
