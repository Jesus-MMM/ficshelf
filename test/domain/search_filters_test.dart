import 'package:ficshelf/domain/repositories/search_repository.dart';
import 'package:ficshelf/presentation/widgets/search/filter_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SearchSort', () {
    test('maps each option to the column AO3 expects', () {
      expect(SearchSort.kudos.column, 'kudos_count');
      expect(SearchSort.hits.column, 'hits');
      expect(SearchSort.bookmarks.column, 'bookmarks_count');
      expect(SearchSort.comments.column, 'comments_count');
      expect(SearchSort.wordCount.column, 'word_count');
      expect(SearchSort.dateUpdated.column, 'revised_at');
      expect(SearchSort.datePosted.column, 'created_at');
      expect(SearchSort.author.column, 'authors_to_sort_on');
      expect(SearchSort.title.column, 'title_to_sort_on');
    });

    test('round trips a column back to its option', () {
      for (final sort in SearchSort.values) {
        expect(SearchSort.fromColumn(sort.column), sort);
      }
    });

    test('falls back to best match for an unknown column', () {
      expect(SearchSort.fromColumn('nonsense'), SearchSort.bestMatch);
    });

    test('has no duplicated columns', () {
      final columns = SearchSort.values.map((sort) => sort.column).toSet();
      expect(columns.length, SearchSort.values.length);
    });
  });

  group('SearchRating', () {
    test('uses AO3 rating ids', () {
      expect(SearchRating.general.id, 1);
      expect(SearchRating.teen.id, 2);
      expect(SearchRating.mature.id, 3);
      expect(SearchRating.explicit.id, 4);
    });
  });

  group('SearchFilters', () {
    test('defaults to kudos, descending, first page', () {
      const filters = SearchFilters();
      expect(filters.sortColumn, 'kudos_count');
      expect(filters.sortDirection, 'desc');
      expect(filters.page, 1);
    });

    test('copyWith only changes the given fields', () {
      const filters = SearchFilters(
        anyField: 'space opera',
        minWords: 1000,
        rating: 2,
      );

      final next = filters.copyWith(sortColumn: 'hits');

      expect(next.anyField, 'space opera');
      expect(next.minWords, 1000);
      expect(next.rating, 2);
      expect(next.sortColumn, 'hits');
      expect(next.sortDirection, filters.sortDirection);
    });

    test('copyWith can reset nullable fields by passing null explicitly', () {
      const filters = SearchFilters(minWords: 1000, sortColumn: 'hits');
      final next = filters.copyWith(sortColumn: 'kudos_count');
      expect(next.minWords, 1000);
      expect(next.sortColumn, 'kudos_count');
    });

    test('carries page numbers for pagination', () {
      final filters = const SearchFilters().copyWith(page: 3);
      expect(filters.page, 3);
    });
  });
}
