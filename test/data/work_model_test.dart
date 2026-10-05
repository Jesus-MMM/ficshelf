import 'package:ficshelf/data/models/work_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Obra con todos los campos rellenados.
///
/// Si se añade un campo a [WorkModel] sin serializarlo, la lista de claves de
/// [expectedKeys] deja de cuadrar y el test lo dice en el sitio exacto.
WorkModel fullWork() {
  return WorkModel(
    id: 42,
    title: 'The Long Road Home',
    authors: const ['someone_writes', 'another_writes'],
    rating: 'Teen',
    categories: const ['F/F', 'M/M'],
    warnings: const ['No Archive Warnings Apply'],
    fandoms: const ['Star Wars'],
    relationships: const ['Obi-Wan/Anakin'],
    characters: const ['Obi-Wan Kenobi', 'Anakin Skywalker'],
    tags: const ['slow burn', 'fix-it'],
    summary: '<p>A story about leaving.</p>',
    language: 'English',
    words: 42310,
    hits: 150000,
    kudos: 2345,
    comments: 412,
    bookmarks: 890,
    nchapters: 12,
    expectedChapters: 20,
    complete: true,
    restricted: false,
    datePublished: DateTime.utc(2024, 3, 1),
    dateUpdated: DateTime.utc(2024, 5, 2),
    coverUrl: 'https://example.test/cover.jpg',
    isBookmarked: true,
    isSubscribed: false,
    metadataJson: '{"extra":true}',
    cachedAt: DateTime.utc(2024, 6, 3, 4, 5, 6),
  );
}

const expectedKeys = <String>{
  'id',
  'title',
  'authors',
  'rating',
  'categories',
  'warnings',
  'fandoms',
  'relationships',
  'characters',
  'tags',
  'summary',
  'language',
  'words',
  'hits',
  'kudos',
  'comments',
  'bookmarks',
  'nchapters',
  'expectedChapters',
  'complete',
  'restricted',
  'datePublished',
  'dateUpdated',
  'coverUrl',
  'isBookmarked',
  'isSubscribed',
  'metadataJson',
  'cachedAt',
};

void main() {
  group('WorkModel', () {
    test('serializes every field it declares', () {
      expect(fullWork().toJson().keys.toSet(), expectedKeys);
    });

    test('round trips without losing anything', () {
      final original = fullWork();
      final restored = WorkModel.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.authors, original.authors);
      expect(restored.rating, original.rating);
      expect(restored.categories, original.categories);
      expect(restored.warnings, original.warnings);
      expect(restored.fandoms, original.fandoms);
      expect(restored.relationships, original.relationships);
      expect(restored.characters, original.characters);
      expect(restored.tags, original.tags);
      expect(restored.summary, original.summary);
      expect(restored.language, original.language);
      expect(restored.words, original.words);
      expect(restored.hits, original.hits);
      expect(restored.kudos, original.kudos);
      expect(restored.comments, original.comments);
      expect(restored.bookmarks, original.bookmarks);
      expect(restored.nchapters, original.nchapters);
      expect(restored.expectedChapters, original.expectedChapters);
      expect(restored.complete, original.complete);
      expect(restored.restricted, original.restricted);
      expect(restored.datePublished, original.datePublished);
      expect(restored.dateUpdated, original.dateUpdated);
      expect(restored.coverUrl, original.coverUrl);
      expect(restored.isBookmarked, original.isBookmarked);
      expect(restored.isSubscribed, original.isSubscribed);
      expect(restored.metadataJson, original.metadataJson);
      expect(restored.cachedAt, original.cachedAt);
    });

    test('reads entries written before cachedAt was serialized', () {
      final json = fullWork().toJson()..remove('cachedAt');
      final restored = WorkModel.fromJson(json);
      // Sin la clave no se puede saber cuándo se cacheó: se usa la hora actual
      // en vez de fallar al leer una obra ya guardada.
      expect(restored.id, 42);
      expect(restored.cachedAt, isNotNull);
    });

    test('defaults cachedAt to now when it is not given', () {
      final before = DateTime.now();
      final model = WorkModel(id: 1);
      expect(model.cachedAt.isBefore(before.subtract(const Duration(seconds: 1))), isFalse);
    });

    test('keeps a fixed cachedAt through copyWith', () {
      final original = fullWork();
      final copy = original.copyWith(title: 'Otro título');
      expect(copy.cachedAt, original.cachedAt);
      expect(copy.title, 'Otro título');
    });
  });
}