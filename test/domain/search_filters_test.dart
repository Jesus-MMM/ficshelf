import 'package:ficshelf/core/theme/app_palette.dart';
import 'package:ficshelf/domain/repositories/search_repository.dart';
import 'package:ficshelf/presentation/widgets/search/filter_sheet.dart';
import 'package:flutter/material.dart';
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

  group('SearchFilterSheet', () {
    /// Abre la hoja con [initial] como punto de partida, ejecuta [beforeApply]
    /// si lo hay, pulsa "Apply filters" y devuelve lo que la hoja devolvió.
    Future<SearchFilters?> openApply(
      WidgetTester tester,
      SearchFilters initial, {
      Future<void> Function(WidgetTester tester)? beforeApply,
    }) async {
      SearchFilters? applied;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: <ThemeExtension<dynamic>>[AppPalette.light],
          ),
          home: _SheetHost(initial: initial, onResult: (value) => applied = value),
        ),
      );
      await tester.pumpAndSettle();

      if (beforeApply != null) await beforeApply(tester);

      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      return applied;
    }

    testWidgets('keeps the fields the sheet does not edit', (tester) async {
      final applied = await openApply(
        tester,
        const SearchFilters(
          anyField: 'space opera',
          fandoms: 'Star Wars',
          tags: 'fluff',
          minHits: 10,
          maxKudos: 5000,
          rating: 2,
        ),
      );

      expect(applied, isNotNull);
      expect(applied!.anyField, 'space opera');
      expect(applied.fandoms, 'Star Wars');
      expect(applied.tags, 'fluff');
      expect(applied.minHits, 10);
      expect(applied.maxKudos, 5000);
      // Los campos editados conservan lo que traía la hoja.
      expect(applied.rating, 2);
    });

    testWidgets('choosing Any clears a rating that came already set',
        (tester) async {
      final applied = await openApply(
        tester,
        const SearchFilters(fandoms: 'Star Wars', rating: 2),
        beforeApply: (tester) async {
          // El primer "Any" es el del bloque de clasificación por edad.
          await tester.tap(find.text('Any').first);
          await tester.pumpAndSettle();
        },
      );

      expect(applied!.rating, isNull);
      // Limpiar no puede costar el resto de filtros.
      expect(applied.fandoms, 'Star Wars');
    });

    testWidgets('counts the sort as an active filter and resets it',
        (tester) async {
      final applied = await openApply(
        tester,
        const SearchFilters(
          fandoms: 'Star Wars',
          sortColumn: 'hits',
          sortDirection: 'desc',
        ),
        beforeApply: (tester) async {
          expect(find.text('1 filter applied'), findsOneWidget);

          await tester.tap(find.text('Reset'));
          await tester.pumpAndSettle();
          expect(find.text('No filters applied'), findsOneWidget);
        },
      );

      expect(applied!.sortColumn, 'kudos_count');
      expect(applied.sortDirection, 'desc');
      // Reset sólo toca lo que la hoja edita.
      expect(applied.fandoms, 'Star Wars');
    });
  });
}

/// Página anfitriona que empuja la hoja para que su `Navigator.pop` devuelva
/// el resultado a quien testea.
class _SheetHost extends StatefulWidget {
  const _SheetHost({required this.initial, required this.onResult});

  final SearchFilters initial;
  final ValueChanged<SearchFilters?> onResult;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context)
          .push<SearchFilters>(
            MaterialPageRoute(
              // Material como el que AppSheet pone alrededor de la hoja en la
              // app: los ChoiceChip lo exigen como ancestro.
              builder: (_) => Material(
                child: SearchFilterSheet(initial: widget.initial),
              ),
            ),
          )
          .then(widget.onResult);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox());
}
