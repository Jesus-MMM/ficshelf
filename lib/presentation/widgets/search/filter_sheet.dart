import '../../../core/constants/translation_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../domain/repositories/search_repository.dart';
import '../common/app_sheet.dart';

/// Opciones de ordenación, con los valores exactos que espera AO3.
///
/// Los nombres de la columna no son inventados: son los que acepta la API, y
/// por eso se definen aquí una sola vez en vez de repetirse en el selector.
enum SearchSort {
  bestMatch('_score', 'Best match'),
  kudos('kudos_count', 'Kudos'),
  hits('hits', 'Hits'),
  bookmarks('bookmarks_count', 'Bookmarks'),
  comments('comments_count', 'Comments'),
  wordCount('word_count', 'Word count'),
  dateUpdated('revised_at', 'Last updated'),
  datePosted('created_at', 'Published'),
  author('authors_to_sort_on', 'Author'),
  title('title_to_sort_on', 'Title');

  const SearchSort(this.column, this.label);

  /// Columna que viaja en la consulta.
  final String column;
  final String label;

  static SearchSort fromColumn(String column) => values.firstWhere(
    (sort) => sort.column == column,
    orElse: () => SearchSort.bestMatch,
  );
}

/// Clasificación por edad de AO3.
///
/// El número es el `rating_ids` que espera la API; la etiqueta es la que ve
/// quien escribe la obra, para no tener que traducir la numeración.
enum SearchRating {
  general(1, 'General'),
  teen(2, 'Teen'),
  mature(3, 'Mature'),
  explicit(4, 'Explicit');

  const SearchRating(this.id, this.label);

  final int id;
  final String label;
}

/// Hoja de filtros de búsqueda.
///
/// Devuelve los filtros ya traducidos a los parámetros de la API, o `null` si
/// se cierra sin aplicar. Se edita sobre una copia local y sólo se escribe en
/// el provider al pulsar "Apply", para que cancelar no deje la búsqueda a
/// medias.
class SearchFilterSheet extends StatefulWidget {
  const SearchFilterSheet({super.key, required this.initial, this.suggest});
  final Future<List<String>> Function(String, String)? suggest;

  final SearchFilters initial;

  /// Abre la hoja y devuelve los filtros aplicados, o `null` si se cancela.
  static Future<SearchFilters?> show(
    BuildContext context,
    SearchFilters initial, {
    Future<List<String>> Function(String, String)? suggest,
  }) {
    return AppSheet.show<SearchFilters>(
      context: context,
      child: SearchFilterSheet(initial: initial, suggest: suggest),
    );
  }

  @override
  State<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<SearchFilterSheet> {
  late final TextEditingController _minWords = TextEditingController(
    text: widget.initial.minWords?.toString() ?? '',
  );
  late final TextEditingController _maxWords = TextEditingController(
    text: widget.initial.maxWords?.toString() ?? '',
  );

  late final _fields = {
    for (final label in [
      'Title',
      'Author',
      'Fandom',
      'Characters',
      'Relationships',
      'Tags',
      'Exclude tags',
    ])
      label: TextEditingController(text: widget.initial.advanced[label]),
  };
  late String? _language = widget.initial.language;
  late int? _category = widget.initial.category;
  String? _value(String label) {
    final v = _fields[label]!.text.trim();
    return v.isEmpty ? null : v;
  }

  int _revision = 0;
  String? _editing;
  List<String> _options = [];
  Future<void> _changed(String label, String text) async {
    final request = ++_revision;
    setState(() {
      _editing = label;
      _options = [];
    });
    final term = text.split(',').last.trim();
    if (label == 'Title' ||
        label == 'Author' ||
        term.length < 2 ||
        widget.suggest == null) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted || request != _revision) return;
    final options = await widget.suggest!(label, term);
    if (mounted && request == _revision) setState(() => _options = options);
  }

  late int? _rating = widget.initial.rating;
  late bool? _completed = widget.initial.completionStatus;
  late SearchSort _sort = SearchSort.fromColumn(widget.initial.sortColumn);
  late bool _descending = widget.initial.sortDirection != 'asc';

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    _minWords.dispose();
    _maxWords.dispose();
    super.dispose();
  }

  int? get _activeCount =>
      _fields.keys.where((k) => _value(k) != null).length +
      (_language == null ? 0 : 1) +
      (_category == null ? 0 : 1) +
      (_rating != null ? 1 : 0) +
      (_completed != null ? 1 : 0) +
      ((_minWords.text.trim().isNotEmpty || _maxWords.text.trim().isNotEmpty)
          ? 1
          : 0) +
      // El orden también es un filtro cuando se sale del que la app aplica
      // por defecto (relevancia, descendente): es lo mismo que cuenta la pantalla
      // de búsqueda, y así el encabezado no dice "No filters applied" con un
      // sort puesto ni el Reset queda deshabilitado.
      ((_sort != SearchSort.bestMatch || !_descending) ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final palette = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(
          title: 'Filters',
          subtitle: _activeCount == 0
              ? 'No filters applied'
              : '$_activeCount ${_activeCount == 1 ? 'filter' : 'filters'} applied',
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              UiConstants.spaceXl,
              0,
              UiConstants.spaceXl,
              UiConstants.spaceLg,
            ),
            children: [
              Text('Content rating', style: theme.textTheme.titleSmall),
              const SizedBox(height: UiConstants.spaceSm),
              Wrap(
                spacing: UiConstants.spaceSm,
                runSpacing: UiConstants.spaceSm,
                children: [
                  _Choice(
                    label: 'Any',
                    selected: _rating == null,
                    onSelected: () => setState(() => _rating = null),
                  ),
                  for (final rating in SearchRating.values)
                    _Choice(
                      label: rating.label,
                      selected: _rating == rating.id,
                      selectedColor: palette.ratingColor(rating.name),
                      onSelected: () => setState(() => _rating = rating.id),
                    ),
                ],
              ),
              const SizedBox(height: UiConstants.spaceXl),
              Text('Completion', style: theme.textTheme.titleSmall),
              const SizedBox(height: UiConstants.spaceSm),
              Wrap(
                spacing: UiConstants.spaceSm,
                children: [
                  _Choice(
                    label: 'Any',
                    selected: _completed == null,
                    onSelected: () => setState(() => _completed = null),
                  ),
                  _Choice(
                    label: 'Complete',
                    selected: _completed == true,
                    selectedColor: palette.success,
                    onSelected: () => setState(() => _completed = true),
                  ),
                  _Choice(
                    label: 'In progress',
                    selected: _completed == false,
                    selectedColor: palette.warning,
                    onSelected: () => setState(() => _completed = false),
                  ),
                ],
              ),
              const SizedBox(height: UiConstants.spaceXl),
              ExpansionTile(
                title: const Text('Advanced search'),
                subtitle: const Text('Title, author, tags and language'),
                tilePadding: EdgeInsets.zero,
                children: [
                  for (final field in _fields.entries) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: TextField(
                        controller: field.value,
                        decoration: InputDecoration(labelText: field.key),
                        onChanged: (text) => _changed(field.key, text),
                      ),
                    ),
                    if (_editing == field.key)
                      for (final option in _options.take(5))
                        ListTile(
                          dense: true,
                          title: Text(option),
                          onTap: () {
                            final parts = field.value.text.split(',')
                              ..removeLast();
                            field.value.text = [...parts, option].join(', ');
                            setState(() {
                              _revision++;
                              _options = [];
                            });
                          },
                        ),
                  ],
                  DropdownButtonFormField<String>(
                    key: ValueKey('lang:$_language'),
                    isExpanded: true,
                    initialValue: _language,
                    decoration: const InputDecoration(labelText: 'Language'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Any language'),
                      ),
                      for (final lang in TranslationConstants.languages)
                        DropdownMenuItem(
                          value: lang.code,
                          child: Text(lang.label),
                        ),
                      if (_language != null &&
                          !TranslationConstants.languages.any(
                            (l) => l.code == _language,
                          ))
                        DropdownMenuItem(
                          value: _language,
                          child: Text(_language!),
                        ),
                    ],
                    onChanged: (v) => setState(() => _language = v),
                  ),
                  DropdownButtonFormField<int>(
                    key: ValueKey('category:$_category'),
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Any category'),
                      ),
                      for (final cat in SearchFilters.categories.entries)
                        DropdownMenuItem(
                          value: cat.key,
                          child: Text(cat.value),
                        ),
                    ],
                    onChanged: (v) => setState(() => _category = v),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Word count', style: theme.textTheme.titleSmall),
              const SizedBox(height: UiConstants.spaceSm),
              Row(
                children: [
                  Expanded(
                    child: _WordField(controller: _minWords, label: 'From'),
                  ),
                  const SizedBox(width: UiConstants.spaceMd),
                  Expanded(
                    child: _WordField(controller: _maxWords, label: 'To'),
                  ),
                ],
              ),
              const SizedBox(height: UiConstants.spaceXl),
              Text('Sort by', style: theme.textTheme.titleSmall),
              const SizedBox(height: UiConstants.spaceSm),
              DropdownButtonFormField<SearchSort>(
                initialValue: _sort,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: [
                  for (final sort in SearchSort.values)
                    DropdownMenuItem(value: sort, child: Text(sort.label)),
                ],
                onChanged: (value) => setState(() => _sort = value ?? _sort),
              ),
              const SizedBox(height: UiConstants.spaceMd),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Ascending'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Descending'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                ],
                selected: {_descending},
                onSelectionChanged: (selection) =>
                    setState(() => _descending = selection.first),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            UiConstants.spaceXl,
            0,
            UiConstants.spaceXl,
            UiConstants.spaceXl,
          ),
          child: Row(
            children: [
              TextButton(
                onPressed: _activeCount == 0 ? null : _reset,
                child: const Text('Reset'),
              ),
              const SizedBox(width: UiConstants.spaceMd),
              Expanded(
                child: FilledButton(
                  onPressed: _apply,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(
                      UiConstants.minTapTarget,
                    ),
                  ),
                  child: const Text('Apply filters'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _reset() {
    setState(() {
      _revision++;
      _options = [];
      _language = null;
      _category = null;
      for (final field in _fields.values) {
        field.clear();
      }
      _minWords.clear();
      _maxWords.clear();
      _rating = null;
      _completed = null;
      _sort = SearchSort.bestMatch;
      _descending = true;
    });
  }

  void _apply() {
    final min = int.tryParse(_minWords.text.trim());
    final max = int.tryParse(_maxWords.text.trim());
    final initial = widget.initial;

    Navigator.of(context).pop(
      SearchFilters(
        anyField: initial.anyField,
        title: _value('Title'),
        author: _value('Author'),
        fandoms: _value('Fandom'),
        characters: _value('Characters'),
        relationships: _value('Relationships'),
        tags: _value('Tags'),
        excludedTags: _value('Exclude tags'),
        language: _language,
        category: _category,
        rating: _rating,
        completionStatus: _completed,
        minWords: min,
        maxWords: max,
        minHits: initial.minHits,
        maxHits: initial.maxHits,
        minKudos: initial.minKudos,
        maxKudos: initial.maxKudos,
        minBookmarks: initial.minBookmarks,
        maxBookmarks: initial.maxBookmarks,
        minComments: initial.minComments,
        maxComments: initial.maxComments,
        sortColumn: _sort.column,
        sortDirection: _descending ? 'desc' : 'asc',
        page: 1,
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.selectedColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) {
    final accent = selectedColor ?? context.colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: accent.withValues(alpha: 0.16),
      side: BorderSide(
        color: selected ? accent : context.colorScheme.outlineVariant,
      ),
      labelStyle: context.theme.textTheme.labelLarge?.copyWith(
        color: selected ? accent : context.colorScheme.onSurface,
      ),
      showCheckmark: true,
      checkmarkColor: accent,
    );
  }
}

class _WordField extends StatelessWidget {
  const _WordField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label, isDense: true),
    );
  }
}
