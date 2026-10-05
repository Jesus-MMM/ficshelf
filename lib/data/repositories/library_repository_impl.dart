import 'package:uuid/uuid.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/entities/bookmark_entity.dart';
import '../../domain/entities/library_item_entity.dart';
import '../../domain/repositories/library_repository.dart';
import '../database/app_database.dart';
import '../models/bookmark_model.dart';
import '../models/library_item.dart';

class LibraryRepositoryImpl implements LibraryRepository {
  final AppDatabase database;

  LibraryRepositoryImpl({required this.database});

  @override
  Future<Result<List<WorkEntity>>> getFavorites() async {
    try {
      final items = database.libraryBox.values
          .where((item) => item.shelf == ShelfType.favorites)
          .toList();
      return Success(items.map((item) => WorkEntity(
        id: item.workId,
        title: item.workTitle,
        authors: item.author != null ? [item.author!] : [],
        complete: item.complete ?? false,
      )).toList());
    } catch (e) {
      return Failure(AppFailure('Failed to get favorites: $e'));
    }
  }

  @override
  Future<Result<void>> addFavorite(WorkEntity work) async {
    try {
      final exists = database.libraryBox.values
          .any((item) => item.workId == work.id && item.shelf == ShelfType.favorites);
      if (!exists) {
        // Una sola clave para Hive y para LibraryItem.id: removeFromLibrary
        // borra por id, y con dos uuid distintos no borraba nada.
        final id = const Uuid().v4();
        await database.libraryBox.put(
          id,
          LibraryItem(
            id: id,
            workId: work.id,
            workTitle: work.title,
            author: work.authors.isNotEmpty ? work.authors.first : null,
            complete: work.complete,
            shelf: ShelfType.favorites,
          ),
        );
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to add favorite: $e'));
    }
  }

  @override
  Future<Result<void>> removeFavorite(int workId) async {
    try {
      final keys = database.libraryBox.keys.where((key) {
        final item = database.libraryBox.get(key);
        return item?.workId == workId && item?.shelf == ShelfType.favorites;
      }).toList();
      for (final key in keys) {
        await database.libraryBox.delete(key);
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to remove favorite: $e'));
    }
  }

  @override
  Future<Result<bool>> isFavorite(int workId) async {
    try {
      final exists = database.libraryBox.values
          .any((item) => item.workId == workId && item.shelf == ShelfType.favorites);
      return Success(exists);
    } catch (e) {
      return Failure(AppFailure('Failed to check favorite: $e'));
    }
  }

  @override
  Future<Result<List<BookmarkEntity>>> getBookmarks() async {
    try {
      final bookmarks = database.bookmarksBox.values.toList();
      bookmarks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return Success(bookmarks.map((b) => BookmarkEntity(
        id: b.id,
        workId: b.workId,
        workTitle: b.workTitle,
        notes: b.notes,
        tags: b.tags,
        private: b.private,
        recommend: b.recommend,
        createdAt: b.createdAt,
      )).toList());
    } catch (e) {
      return Failure(AppFailure('Failed to get bookmarks: $e'));
    }
  }

  @override
  Future<Result<void>> addBookmark(BookmarkEntity bookmark) async {
    try {
      await database.bookmarksBox.put(
        bookmark.id,
        BookmarkModel(
          id: bookmark.id,
          workId: bookmark.workId,
          workTitle: bookmark.workTitle,
          notes: bookmark.notes,
          tags: bookmark.tags,
          private: bookmark.private,
          recommend: bookmark.recommend,
        ),
      );
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to add bookmark: $e'));
    }
  }

  @override
  Future<Result<void>> removeBookmark(String bookmarkId) async {
    try {
      await database.bookmarksBox.delete(bookmarkId);
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to remove bookmark: $e'));
    }
  }

  @override
  Future<Result<List<LibraryItemEntity>>> getLibraryItems({String? shelf}) async {
    try {
      var items = database.libraryBox.values.toList();
      if (shelf != null) {
        final shelfEnum = ShelfType.values.firstWhere(
          (s) => s.name == shelf,
          orElse: () => ShelfType.readingList,
        );
        items = items.where((item) => item.shelf == shelfEnum).toList();
      }
      items.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      return Success(items.map((item) => LibraryItemEntity(
        id: item.id,
        workId: item.workId,
        workTitle: item.workTitle,
        author: item.author,
        complete: item.complete,
        shelf: _mapShelf(item.shelf),
        customTags: item.customTags,
        addedAt: item.addedAt,
        notes: item.notes,
      )).toList());
    } catch (e) {
      return Failure(AppFailure('Failed to get library items: $e'));
    }
  }

  @override
  Future<Result<void>> addToLibrary(LibraryItemEntity item) async {
    try {
      await database.libraryBox.put(
        item.id,
        LibraryItem(
          id: item.id,
          workId: item.workId,
          workTitle: item.workTitle,
          author: item.author,
          complete: item.complete,
          shelf: _mapShelfEntity(item.shelf),
          customTags: item.customTags,
          notes: item.notes,
        ),
      );
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to add to library: $e'));
    }
  }

  @override
  Future<Result<void>> removeFromLibrary(String itemId) async {
    try {
      // Clave e id son lo mismo en las filas nuevas; las escritas antes de que
      // coincidieran sólo se encuentran comparando por id.
      await database.libraryBox.delete(itemId);
      final legacyKeys = database.libraryBox.keys
          .where((key) => database.libraryBox.get(key)?.id == itemId)
          .toList();
      for (final key in legacyKeys) {
        await database.libraryBox.delete(key);
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to remove from library: $e'));
    }
  }

  @override
  Future<Result<void>> moveToShelf(String itemId, String shelf) async {
    try {
      final item = database.libraryBox.get(itemId);
      if (item != null) {
        final shelfEnum = ShelfType.values.firstWhere(
          (s) => s.name == shelf,
          orElse: () => ShelfType.readingList,
        );
        await database.libraryBox.put(
          itemId,
          LibraryItem(
            id: item.id,
            workId: item.workId,
            workTitle: item.workTitle,
            author: item.author,
            complete: item.complete,
            shelf: shelfEnum,
            customTags: item.customTags,
            notes: item.notes,
          ),
        );
      }
      return const Success(null);
    } catch (e) {
      return Failure(AppFailure('Failed to move item: $e'));
    }
  }

  ShelfTypeEntity _mapShelf(ShelfType shelf) {
    switch (shelf) {
      case ShelfType.favorites: return ShelfTypeEntity.favorites;
      case ShelfType.readingList: return ShelfTypeEntity.readingList;
      case ShelfType.custom: return ShelfTypeEntity.custom;
      case ShelfType.wantToRead: return ShelfTypeEntity.wantToRead;
      case ShelfType.reading: return ShelfTypeEntity.reading;
      case ShelfType.completed: return ShelfTypeEntity.completed;
      case ShelfType.onHold: return ShelfTypeEntity.onHold;
      case ShelfType.dropped: return ShelfTypeEntity.dropped;
    }
  }

  ShelfType _mapShelfEntity(ShelfTypeEntity shelf) {
    switch (shelf) {
      case ShelfTypeEntity.favorites: return ShelfType.favorites;
      case ShelfTypeEntity.readingList: return ShelfType.readingList;
      case ShelfTypeEntity.custom: return ShelfType.custom;
      case ShelfTypeEntity.wantToRead: return ShelfType.wantToRead;
      case ShelfTypeEntity.reading: return ShelfType.reading;
      case ShelfTypeEntity.completed: return ShelfType.completed;
      case ShelfTypeEntity.onHold: return ShelfType.onHold;
      case ShelfTypeEntity.dropped: return ShelfType.dropped;
    }
  }
}
