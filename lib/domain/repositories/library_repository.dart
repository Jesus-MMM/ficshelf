import '../../core/errors/result.dart';
import '../entities/work_entity.dart';
import '../entities/bookmark_entity.dart';
import '../entities/library_item_entity.dart';

abstract class LibraryRepository {
  Future<Result<List<WorkEntity>>> getFavorites();
  Future<Result<void>> addFavorite(int workId);
  Future<Result<void>> removeFavorite(int workId);
  Future<Result<bool>> isFavorite(int workId);

  Future<Result<List<BookmarkEntity>>> getBookmarks();
  Future<Result<void>> addBookmark(BookmarkEntity bookmark);
  Future<Result<void>> removeBookmark(String bookmarkId);

  Future<Result<List<LibraryItemEntity>>> getLibraryItems({String? shelf});
  Future<Result<void>> addToLibrary(LibraryItemEntity item);
  Future<Result<void>> removeFromLibrary(String itemId);
  Future<Result<void>> moveToShelf(String itemId, String shelf);
}
