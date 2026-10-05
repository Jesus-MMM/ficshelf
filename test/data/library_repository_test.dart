import 'dart:io';

import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/data/database/app_database.dart';
import 'package:ficshelf/data/database/hive_adapters.dart';
import 'package:ficshelf/data/models/library_item.dart';
import 'package:ficshelf/data/repositories/library_repository_impl.dart';
import 'package:ficshelf/domain/entities/library_item_entity.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

WorkEntity work({
  int id = 42,
  String? title = 'The Long Road Home',
  List<String> authors = const ['someone_writes'],
  bool complete = true,
}) =>
    WorkEntity(id: id, title: title, authors: authors, complete: complete);

void main() {
  late AppDatabase database;
  late LibraryRepositoryImpl repository;

  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('ao3_library_test').path);
    if (!Hive.isAdapterRegistered(7)) {
      Hive.registerAdapter(LibraryItemAdapter());
    }
  });

  setUp(() async {
    database = AppDatabase();
    database.libraryBox = await Hive.openBox<LibraryItem>('library_test');
    await database.libraryBox.clear();
    repository = LibraryRepositoryImpl(database: database);
  });

  tearDownAll(() async {
    await Hive.deleteBoxFromDisk('library_test');
    await Hive.close();
  });

  group('addFavorite', () {
    test('persists title, author and completion status', () async {
      await repository.addFavorite(work());

      final favorites = await repository.getFavorites();
      final stored = favorites.when(
        (value) => value,
        (error) => fail('should not fail'),
      );

      expect(stored, hasLength(1));
      expect(stored.single.id, 42);
      expect(stored.single.title, 'The Long Road Home');
      expect(stored.single.authors, ['someone_writes']);
      expect(stored.single.complete, isTrue);
    });

    test('uses the same key for Hive and LibraryItem.id', () async {
      await repository.addFavorite(work());

      final entry = database.libraryBox.values.single;
      expect(database.libraryBox.containsKey(entry.id), isTrue);
    });

    test('does not duplicate the work when marked twice', () async {
      await repository.addFavorite(work());
      await repository.addFavorite(work());

      expect(database.libraryBox.length, 1);
    });

    test('keeps the title when the work has no author', () async {
      await repository.addFavorite(work(authors: []));

      final stored = await repository.getFavorites();
      expect(
        stored.when((value) => value.single, (error) => fail('no error')),
        predicate<WorkEntity>(
          (w) => w.title == 'The Long Road Home' && w.authors.isEmpty,
        ),
      );
    });
  });

  group('removeFavorite', () {
    test('deletes the stored row', () async {
      await repository.addFavorite(work());

      final result = await repository.removeFavorite(42);

      expect(result, isA<Success<void>>());
      expect(database.libraryBox, isEmpty);
      expect(
        (await repository.isFavorite(42)).when(
          (value) => value,
          (error) => true,
        ),
        isFalse,
      );
    });
  });

  group('removeFromLibrary', () {
    test('deletes a row by its id', () async {
      await repository.addFavorite(work());
      final itemId = database.libraryBox.values.single.id;

      final result = await repository.removeFromLibrary(itemId);

      expect(result, isA<Success<void>>());
      expect(database.libraryBox, isEmpty);
    });

    test('deletes legacy rows whose Hive key is not their id', () async {
      // Filas escritas antes de que clave e id coincidieran: la eliminación
      // antigua borraba por id, que no era la clave, y no borraba nada.
      database.libraryBox.put('legacy-key', LibraryItem(
        id: 'row-id',
        workId: 7,
        workTitle: 'Old row',
        shelf: ShelfType.readingList,
      ));

      final result = await repository.removeFromLibrary('row-id');

      expect(result, isA<Success<void>>());
      expect(database.libraryBox, isEmpty);
    });

    test('leaves other rows untouched', () async {
      await repository.addFavorite(work());
      await repository.addFavorite(work(id: 43, title: 'Other'));

      // La caja itera por clave (uuid): localizar la fila por obra, no por orden.
      final target = database.libraryBox.values
          .singleWhere((item) => item.workId == 42);
      await repository.removeFromLibrary(target.id);

      expect(database.libraryBox.length, 1);
      expect(database.libraryBox.values.single.workId, 43);
    });
  });

  group('getLibraryItems', () {
    test('maps the completion status through to the entity', () async {
      await repository.addFavorite(work());
      database.libraryBox.put('known', LibraryItem(
        id: 'known',
        workId: 99,
        workTitle: 'Unknown state',
        shelf: ShelfType.readingList,
      ));

      final items = await repository.getLibraryItems();
      final stored = items.when(
        (value) => value,
        (error) => fail('should not fail'),
      );

      final favorite = stored.singleWhere((item) => item.workId == 42);
      final legacy = stored.singleWhere((item) => item.workId == 99);
      expect(favorite.complete, isTrue);
      // Sin el campo guardado no se sabe: no se afirma nada.
      expect(legacy.complete, isNull);
      expect(favorite.shelf, ShelfTypeEntity.favorites);
    });
  });
}
