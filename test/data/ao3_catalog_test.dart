import 'package:ficshelf/core/errors/exceptions.dart';
import 'package:ficshelf/data/datasources/remote/ao3_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('media index ignores featured works and external links', () {
    final rows = parseCatalog((
      path: '/media',
      html: '''
      <div id="main"><ul class="media fandom index group"><li>
      <h3><a href="/media/Anime%20*a*%20Manga/fandoms">Anime &amp; Manga</a></h3>
      <a href="/tags/Example/works">Example</a>
      <h3><a href="https://example.com/">Other site</a></h3>
      </li></ul></div>''',
    )).entries;
    expect(rows.single.name, 'Anime & Manga');
    expect(rows.single.path, '/media/Anime%20*a*%20Manga/fandoms');
  });

  test('fandom groups retain the index letter and work count', () {
    final page = parseCatalog((
      path: '/media/Theater/fandoms',
      html: '''
      <div id="main"><li class="letter listbox" id="letter-あ">
      <ul class="tags"><li><a href="/tags/abc/works" class="tag">あ &amp; B</a>
      (1,203)</li></ul></li></div>''',
    ));
    expect(page.entries.single.initial, 'あ');
    expect(page.entries.single.count, 1203);
    expect(page.entries.single.name, 'あ & B');
  });

  test('tag index keeps punctuation, page, usage count and next link', () {
    final path = tagIndexPath(CatalogType.relationship, 2, query: 'A/B & C+');
    final params = Uri.parse(path).queryParameters;
    expect(params['tag_search[name]'], 'A/B & C+');
    expect(params['tag_search[type]'], 'Relationship');
    expect(params['page'], '2');
    final page = parseCatalog((
      path: path,
      html: '''
      <div id="main"><ol class="tag index group"><li><span class="canonical">
      Relationship: <a href="/tags/A*s*B">A/B</a> &lrm;(128)</span></li></ol>
      <ol class="pagination"><li><a rel="next" href="?page=3">Next</a></li></ol></div>''',
    ));
    expect(page.entries.single.count, 128);
    expect(page.hasNext, isTrue);
    final filters = CatalogType.relationship.works(
      page.entries.single.name,
      fandom: 'A & B',
    );
    expect(filters.fandoms, 'A & B');
    expect(filters.relationships, 'A/B');
    expect(filters.title, isNull);
    expect(CatalogType.tag.works('Fluff').tags, 'Fluff');
    expect(CatalogType.character.works('Mary').characters, 'Mary');
    expect(CatalogType.fandom.works('Original Work').fandoms, 'Original Work');
  });

  test('unavailable pages are distinct from an empty tag result', () {
    final path = tagIndexPath(CatalogType.tag, 1);
    expect(
      () => parseCatalog((path: path, html: 'Try later')),
      throwsA(isA<NetworkException>()),
    );
    expect(
      parseCatalog((
        path: path,
        html: '<div id="main"><ol class="tag index"></ol></div>',
      )).entries,
      isEmpty,
    );
  });
}
