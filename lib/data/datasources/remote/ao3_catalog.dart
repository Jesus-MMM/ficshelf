import 'package:html/parser.dart' show parse;
import '../../../core/errors/exceptions.dart';
import '../../../domain/repositories/search_repository.dart';

enum CatalogType {
  fandom('Fandom', 'Fandoms'),
  tag('Freeform', 'Additional tags'),
  character('Character', 'Characters'),
  relationship('Relationship', 'Relationships');

  const CatalogType(this.code, this.label);
  final String code;
  final String label;

  SearchFilters works(String name, {String? fandom}) => SearchFilters(
    fandoms: this == CatalogType.fandom ? name : fandom,
    tags: this == tag ? name : null,
    characters: this == character ? name : null,
    relationships: this == relationship ? name : null,
    sortColumn: 'revised_at',
  );
}

typedef CatalogEntry = ({String name, String path, int count, String initial});
typedef CatalogPage = ({List<CatalogEntry> entries, bool hasNext});

String tagIndexPath(
  CatalogType type,
  int page, {
  String query = '',
  bool alphabetical = false,
}) => Uri(
  path: '/tags/search',
  queryParameters: {
    'tag_search[type]': type.code,
    'tag_search[wrangling_status]': 'canonical',
    'tag_search[sort_column]': alphabetical ? 'name' : 'uses',
    'tag_search[sort_direction]': alphabetical ? 'asc' : 'desc',
    if (query.isNotEmpty) 'tag_search[name]': query,
    'page': '$page',
  },
).toString();

bool isMediumPath(String path) =>
    RegExp(r'^/media/[^/?#\\]+/fandoms$').hasMatch(path);

// Runs off the UI thread: a single medium may contain thousands of fandoms.
CatalogPage parseCatalog(({String path, String html}) input) {
  final main = parse(input.html).querySelector('#main');
  final media = input.path == '/media';
  final tags = input.path.startsWith('/tags/search?');
  final selector = media
      ? 'ul.media.fandom h3 a'
      : tags
      ? 'ol.tag.index li a[href^="/tags/"]'
      : '.letter ul.tags a.tag';
  final rows = <CatalogEntry>[];
  final seen = <String>{};
  final countPattern = RegExp(r'\(([\d,]+)\)\s*$');
  if (main != null) {
    for (final link in main.querySelectorAll(selector)) {
      final path = link.attributes['href'] ?? '';
      final name = link.text.trim();
      if (name.isEmpty ||
          (media ? !isMediumPath(path) : !path.startsWith('/tags/')) ||
          !seen.add(path)) {
        continue;
      }
      final count = media
          ? null
          : countPattern.firstMatch(link.parent?.text ?? '')?[1];
      var ancestor = link.parent;
      while (ancestor != null && !ancestor.classes.contains('letter')) {
        ancestor = ancestor.parent;
      }
      final group = ancestor?.id;
      rows.add((
        name: name,
        path: path,
        count: int.tryParse(count?.replaceAll(',', '') ?? '') ?? 0,
        initial: group?.replaceFirst('letter-', '') ?? '',
      ));
    }
  }
  if (rows.isEmpty && !(tags && main?.querySelector('ol.tag.index') != null)) {
    throw NetworkException(
      'AO3 could not load this index. Check your connection or try again later.',
    );
  }
  return (
    entries: rows,
    hasNext:
        main?.querySelector(
          '.pagination a[rel~="next"], .pagination a.next_page',
        ) !=
        null,
  );
}
