import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/reading_history_entity.dart';
import '../providers/library_provider.dart';
import '../providers/history_provider.dart';

class HomeState {
  final List<WorkEntity> continueReading;
  final List<WorkEntity> favorites;
  final List<ReadingHistoryEntity> recentHistory;
  final bool isLoading;

  const HomeState({
    this.continueReading = const [],
    this.favorites = const [],
    this.recentHistory = const [],
    this.isLoading = false,
  });
}

final homeProvider = FutureProvider<HomeState>((ref) async {
  final favoritesAsync = ref.watch(favoritesProvider);
  final historyAsync = ref.watch(readingHistoryProvider);

  final favorites = favoritesAsync.valueOrNull ?? [];
  final history = historyAsync.valueOrNull ?? [];

  return HomeState(
    favorites: favorites,
    recentHistory: history,
    continueReading: [],
  );
});
