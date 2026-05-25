import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/library_item_entity.dart';
import '../../domain/entities/bookmark_entity.dart';
import '../../domain/repositories/library_repository.dart';
import '../../data/repositories/library_repository_impl.dart';
import 'database_provider.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final db = ref.read(databaseProvider);
  return LibraryRepositoryImpl(database: db);
});

final favoritesProvider = FutureProvider<List<WorkEntity>>((ref) async {
  final repo = ref.read(libraryRepositoryProvider);
  final result = await repo.getFavorites();
  return result.when(
    (favs) => favs,
    (error) => throw error,
  );
});

final isFavoriteProvider = FutureProvider.family<bool, int>((ref, workId) async {
  final repo = ref.read(libraryRepositoryProvider);
  final result = await repo.isFavorite(workId);
  return result.when(
    (isFav) => isFav,
    (error) => false,
  );
});

final bookmarksProvider = FutureProvider<List<BookmarkEntity>>((ref) async {
  final repo = ref.read(libraryRepositoryProvider);
  final result = await repo.getBookmarks();
  return result.when(
    (bookmarks) => bookmarks,
    (error) => throw error,
  );
});

final libraryItemsProvider = FutureProvider.family<List<LibraryItemEntity>, String?>(
  (ref, shelf) async {
    final repo = ref.read(libraryRepositoryProvider);
    final result = await repo.getLibraryItems(shelf: shelf);
    return result.when(
      (items) => items,
      (error) => throw error,
    );
  },
);
