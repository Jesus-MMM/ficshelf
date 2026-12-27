import 'dart:async';
import 'package:ficshelf/core/errors/result.dart';
import 'package:ficshelf/domain/entities/work_entity.dart';
import 'package:ficshelf/domain/repositories/search_repository.dart';
import 'package:ficshelf/presentation/providers/search_provider.dart';
import 'package:ao3_client/ao3.dart' as ao3;
import 'package:flutter_test/flutter_test.dart';
import 'search_history_test.dart' show FakeSearchRepository, containerWith;

const title = 'A World of Reversed Sexual Morality: John-San';
final exact = WorkEntity(id: 42, title: title);
final popular = WorkEntity(id: 3, title: 'Other work', kudos: 999);

typedef Page = Result<Map<String, dynamic>>;
Page page(List<WorkEntity> works, {int pages = 1}) => Success({
  'results': works,
  'totalResults': pages == 1 ? works.length : 21,
  'pages': pages,
});

class _Search extends FakeSearchRepository {
  _Search(this.respond);
  final Future<Page> Function(SearchFilters) respond;
  final requests = <SearchFilters>[];

  @override
  Future<Page> searchWithTotal(SearchFilters filters) {
    requests.add(filters);
    return respond(filters);
  }
}

void main() {
  test('searches the main title but ranks by the complete subtitle', () async {
    final repo = _Search((f) async {
      if (f.anyField != 'A World of Reversed Sexual Morality') return page([]);
      return page([
        WorkEntity(id: 8, title: '${f.anyField}: Another story'),
        exact,
      ]);
    });
    final container = containerWith(repository: repo);
    addTearDown(container.dispose);
    await container.read(searchProvider.notifier).search(title);
    final state = container.read(searchProvider);
    expect(state.query, title);
    expect(state.results.first.id, 42);
    expect(repo.requests, hasLength(1));
  });

  test(
    'exact title beats popularity unless a sort was explicitly chosen',
    () async {
      final repo = _Search((_) async => page([popular, exact]));
      final container = containerWith(repository: repo);
      addTearDown(container.dispose);
      final search = container.read(searchProvider.notifier);
      await search.search('A WORLD of reversed sexual morality — John San');
      expect(container.read(searchProvider).results.first.id, 42);
      expect(repo.requests.single.sortColumn, '_score');
      await search.applyFilters(const SearchFilters(sortColumn: 'kudos_count'));
      expect(container.read(searchProvider).results.first.id, 3);
    },
  );

  test(
    'title lookup keeps filters and promotes a later match only once',
    () async {
      final repo = _Search((f) async {
        if (f.title != null) return page([exact]);
        return page(f.page == 1 ? [popular] : [exact], pages: 2);
      });
      final container = containerWith(repository: repo);
      addTearDown(container.dispose);
      final search = container.read(searchProvider.notifier);
      await search.search(title, filters: const SearchFilters(minWords: 500));
      expect(repo.requests.last.title, 'A World of Reversed Sexual Morality');
      expect(repo.requests.last.minWords, 500);
      expect(repo.requests.last.anyField, '');
      expect(container.read(searchProvider).results.first.id, 42);
      await search.loadMore();
      expect(container.read(searchProvider).results.map((w) => w.id), [42, 3]);
      expect(container.read(searchProvider).canLoadMore, isFalse);
    },
  );

  test('late responses cannot overwrite new results or undo clear', () async {
    final slow = Completer<Page>();
    final repo = _Search(
      (f) async => f.anyField == 'slow' ? slow.future : page([exact]),
    );
    final container = containerWith(repository: repo);
    addTearDown(container.dispose);
    final search = container.read(searchProvider.notifier);
    final old = search.search('slow');
    await search.search(title);
    slow.complete(page([popular]));
    await old;
    expect(container.read(searchProvider).results.single.id, 42);
    final pending = search.search(title);
    search.clear();
    await pending;
    expect(container.read(searchProvider).isIdle, isTrue);
  });

  test(
    'AO3 request preserves special characters and parses result ranges',
    () async {
      const text = 'A & B + C #1 = 100%';
      final search = ao3.Search(
        anyField: text,
        fetchHtml: (url) async {
          expect(Uri.parse(url).queryParameters['work_search[query]'], text);
          return '''<div id="main"><h3 class="heading">1 - 20 of 1,234 Found</h3>
      <ol class="work index group"><li role="article"><h4>
      <a href="/works/42">$title</a></h4></li></ol></div>''';
        },
      );
      await search.update();
      expect(search.results.single.title, title);
      expect(search.totalResults, 1234);
      expect(search.pages, 62);
    },
  );
}
