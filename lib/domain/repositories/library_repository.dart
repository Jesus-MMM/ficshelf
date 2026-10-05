import '../../core/errors/result.dart';
import '../entities/work_entity.dart';
import '../entities/bookmark_entity.dart';
import '../entities/library_item_entity.dart';

abstract class LibraryRepository {
  Future<Result<List<WorkEntity>>> getFavorites();

  /// Marca [work] como favorita.
  ///
  /// Recibe la entidad completa, no sólo el id: es lo que hay en pantalla en
  /// el momento de marcar, y guardar título, autor y estado aquí es lo que
  /// evita tarjetas "Untitled" y badges "In progress" eternos.
  Future<Result<void>> addFavorite(WorkEntity work);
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
