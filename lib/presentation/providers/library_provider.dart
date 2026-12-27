import 'dart:async';
import 'settings_provider.dart';
import 'download_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/bookmark_entity.dart';
import '../../domain/entities/library_item_entity.dart';
import '../../domain/entities/work_entity.dart';
import '../../domain/repositories/library_repository.dart';
import '../../data/repositories/library_repository_impl.dart';
import 'database_provider.dart';
import 'history_provider.dart';

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final db = ref.read(databaseProvider);
  return LibraryRepositoryImpl(database: db);
});

final favoritesProvider = FutureProvider<List<WorkEntity>>((ref) async {
  final result = await ref.read(libraryRepositoryProvider).getFavorites();
  return result.when((favs) => favs, (error) => throw error);
});

final isFavoriteProvider = FutureProvider.family<bool, int>((
  ref,
  workId,
) async {
  final result = await ref.read(libraryRepositoryProvider).isFavorite(workId);
  return result.when((isFav) => isFav, (error) => false);
});

final bookmarksProvider = FutureProvider<List<BookmarkEntity>>((ref) async {
  final result = await ref.read(libraryRepositoryProvider).getBookmarks();
  return result.when((bookmarks) => bookmarks, (error) => throw error);
});

/// Ítems de una estantería.
///
/// La clave es el enum, no una cadena: así ninguna pantalla puede pedir una
/// estantería inexistente y el nombre se traduce una sola vez, aquí.
final libraryItemsProvider =
    FutureProvider.family<List<LibraryItemEntity>, ShelfTypeEntity?>((
      ref,
      shelf,
    ) async {
      final result = await ref
          .read(libraryRepositoryProvider)
          .getLibraryItems(shelf: shelf?.name);
      return result.when((items) => items, (error) => throw error);
    });

/// Recuento de obras por estantería.
///
/// Se calcula a partir de una sola lectura de la biblioteca local (todos los
/// ítems) en vez de lanzar una consulta por estantería: la rejilla de la
/// biblioteca muestra contadores y así no hay N peticiones al abrirla.
final libraryCountsProvider = FutureProvider<Map<ShelfTypeEntity, int>>((
  ref,
) async {
  final result = await ref.read(libraryRepositoryProvider).getLibraryItems();
  final counts = <ShelfTypeEntity, int>{};
  result.when((items) {
    for (final item in items) {
      counts[item.shelf] = (counts[item.shelf] ?? 0) + 1;
    }
  }, (error) => counts);
  return counts;
});

/// Alterna el estado de favorito de una obra desde cualquier pantalla.
///
/// Centraliza la escritura y la invalidación de todo lo que depende del
/// favorito (tarjeta, ficha de obra, biblioteca, contadores), de modo que no
/// aparezcan estados desincronizados entre pantallas.
final favoriteControllerProvider = Provider<FavoriteController>((ref) {
  return FavoriteController(ref);
});

class FavoriteController {
  FavoriteController(this._ref);

  final Ref _ref;

  /// Devuelve `true` si la obra ha quedado como favorita, `false` si se ha
  /// quitado. `null` si la operación falló.
  ///
  /// Recibe la entidad y no un id para que al marcar se guarden título, autor
  /// y estado: es lo único que el favorito podrá mostrar después.
  Future<bool?> toggle(WorkEntity work) async {
    final repository = _ref.read(libraryRepositoryProvider);
    final isFavorite = await repository.isFavorite(work.id);
    final wasFavorite = isFavorite.when((value) => value, (error) => false);

    final result = wasFavorite
        ? await repository.removeFavorite(work.id)
        : await repository.addFavorite(work);
    final succeeded = result is Success<void>;
    if (succeeded) _invalidate(work.id);
    if (succeeded &&
        !wasFavorite &&
        _ref.read(settingsProvider).valueOrNull?.autoDownload == true) {
      unawaited(_ref.read(downloadRepositoryProvider).downloadWork(work.id));
    }
    return succeeded ? !wasFavorite : null;
  }

  void _invalidate(int workId) {
    _ref
      ..invalidate(isFavoriteProvider(workId))
      ..invalidate(favoritesProvider)
      ..invalidate(libraryCountsProvider)
      ..invalidate(libraryItemsProvider)
      ..invalidate(continueReadingProvider);
  }
}
