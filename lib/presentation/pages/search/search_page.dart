import '../../providers/database_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/search_history_entity.dart';
import '../../../domain/repositories/search_repository.dart';
import '../../providers/search_provider.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/skeletons.dart';
import '../../widgets/search/filter_sheet.dart';
import '../../widgets/work/work_result_card.dart';

/// Búsqueda en AO3.
///
/// Tres estados bien separados: en reposo (historial real, sin listas de
/// fandoms inventadas), cargando (esqueleto con la forma de los resultados) y
/// con resultados (paginados, con los filtros visibles). El campo de búsqueda
/// es siempre el foco de la pantalla.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.catalogFilters});
  final SearchFilters? catalogFilters;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

int? ao3WorkId(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      !['archiveofourown.org', 'www.archiveofourown.org'].contains(uri.host)) {
    return null;
  }
  final match = RegExp(r'(?:^|/)works/(\d+)(?:/|$)').firstMatch(uri.path);
  return int.tryParse(match?[1] ?? '');
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode = FocusNode();

  /// El campo se construye una sola vez: ni escribir ni recibir resultados
  /// reconstruye el `TextField` (sólo el botón de limpiar y la insignia de
  /// filtros escuchan lo que les corresponde).
  late final Widget _searchField = _SearchField(
    controller: _searchCtrl,
    focusNode: _focusNode,
    onChanged: (text) => ref
        .read(searchProvider.notifier)
        .debouncedSearch(ao3WorkId(text) == null ? text : ''),
    onSubmitted: _runSearch,
    onClear: _clear,
    onFilters: _openFilters,
    onSaved: _saved,
  );

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    if (widget.catalogFilters case final filters?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(searchProvider.notifier).search('', filters: filters);
        }
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 320) {
      ref.read(searchProvider.notifier).loadMore();
    }
  }

  /// Vuelve al estado en reposo: limpia la consulta, los resultados y el
  /// historial de scroll, y devuelve el foco al campo.
  void _clear() {
    _searchCtrl.clear();
    // Sin resultados en pantalla el controller no está atado a ninguna
    // scroll view: saltaría "not attached to any scroll views".
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    ref.read(searchProvider.notifier).clear();
    _focusNode.requestFocus();
  }

  Future<List<String>> _suggest(String field, String term) async {
    final values = <String>{};
    for (final w in ref.read(databaseProvider).worksBox.values) {
      final names = switch (field) {
        'Fandom' => w.fandoms,
        'Characters' => w.characters,
        'Relationships' => w.relationships,
        _ => w.tags,
      };
      values.addAll(
        names.where((n) => n.toLowerCase().contains(term.toLowerCase())),
      );
    }
    if (values.length < 5) {
      try {
        final ds = ref.read(ao3RemoteDataSourceProvider);
        final rows = await ds
            .suggestions(field, term)
            .timeout(const Duration(seconds: 4));
        values.addAll(rows);
      } catch (_) {
        /* Las sugerencias locales funcionan sin conexión. */
      }
    }
    return values.toList();
  }

  Future<void> _saved() async {
    final box = ref.read(databaseProvider).local;
    final selected = await showModalBottomSheet<SearchFilters>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final saved = Map<String, dynamic>.from(
            box.get('searches', defaultValue: {}),
          );
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    'Saved searches',
                    style: context.theme.textTheme.headlineMedium,
                  ),
                ),
                ListTile(
                  title: const Text('Save current search'),
                  leading: const Icon(Icons.add),
                  onTap: () async {
                    final name = await showDialog<String>(
                      context: ctx,
                      builder: (dialog) => AlertDialog(
                        title: const Text('Search name'),
                        content: TextField(
                          autofocus: true,
                          maxLength: 80,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (v) => Navigator.pop(dialog, v.trim()),
                        ),
                      ),
                    );
                    if (name == null || name.isEmpty || !ctx.mounted) return;
                    final filters =
                        ref.read(searchProvider).filters ??
                        const SearchFilters();
                    saved[name] = filters
                        .copyWith(anyField: _searchCtrl.text.trim())
                        .toMap();
                    await box.put('searches', saved);
                    if (ctx.mounted) refresh(() {});
                  },
                ),
                for (final entry in saved.entries)
                  ListTile(
                    title: Text(entry.key),
                    onTap: () =>
                        Navigator.pop(ctx, SearchFilters.fromMap(entry.value)),
                    trailing: IconButton(
                      tooltip: 'Delete saved search',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        saved.remove(entry.key);
                        await box.put('searches', saved);
                        if (ctx.mounted) refresh(() {});
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || selected == null) return;
    _searchCtrl.text = selected.anyField ?? '';
    await ref
        .read(searchProvider.notifier)
        .search(_searchCtrl.text, filters: selected);
  }

  Future<void> _openFilters() async {
    final applied = await SearchFilterSheet.show(
      context,
      ref.read(searchProvider).filters ?? const SearchFilters(),
      suggest: _suggest,
    );
    if (applied == null || !mounted) return;
    await ref
        .read(searchProvider.notifier)
        .search(
          _searchCtrl.text,
          filters: applied.copyWith(anyField: _searchCtrl.text.trim()),
        );
  }

  void _runSearch(String query) {
    final id = ao3WorkId(query);
    if (id != null) {
      _focusNode.unfocus();
      context.push('/work/$id');
      return;
    }
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    // Envío explícito: es lo que graba el historial, no cada tecla con debounce.
    ref.read(searchProvider.notifier).submit(query);
  }

  /// Repite una consulta del historial desde el propio campo, para que lo que
  /// se busca y lo que se ve no se desincronicen.
  void _selectFromHistory(String query) {
    _searchCtrl
      ..text = query
      ..selection = TextSelection.collapsed(offset: query.length);
    _focusNode.unfocus();
    _runSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final browsing = widget.catalogFilters != null;
    final fandom = state.filters?.fandoms;

    return Scaffold(
      appBar: browsing
          ? AppBar(
              title: Text(
                state.totalResults > 0
                    ? '${state.totalResults} works'
                    : 'Works',
              ),
              actions: [
                if (fandom != null && fandom.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => context.push(
                      Uri(
                        path: '/tags',
                        queryParameters: {'fandom': fandom},
                      ).toString(),
                    ),
                    icon: const Icon(Icons.local_offer_outlined),
                    label: const Text('Tags'),
                  ),
                _FilterButton(onFilters: _openFilters),
              ],
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (!browsing) ...[
              _searchField,
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: UiConstants.pagePadding,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        icon: const Icon(Icons.explore_outlined),
                        label: const Text('Fandoms'),
                        onPressed: () => context.push('/fandoms'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        icon: const Icon(Icons.local_offer_outlined),
                        label: const Text('Tags'),
                        onPressed: () => context.push('/tags'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_hasActiveFilters(state))
              _ActiveFilters(filters: state.filters!, onRemove: _openFilters),
            Expanded(child: _buildBody(state)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(SearchState state) {
    if (state.isIdle && widget.catalogFilters != null) {
      return const Center(child: Text('Choose filters to browse works.'));
    }
    if (state.isIdle) return _IdleState(onSelected: _selectFromHistory);
    if (state.error != null && state.results.isEmpty) {
      return AppErrorView(
        error: state.error,
        onRetry: () => _runSearch(state.query),
      );
    }
    if (state.isLoading && state.results.isEmpty) {
      return const WorkListSkeleton();
    }
    if (state.results.isEmpty) return _NoResults(query: state.query);

    return ListView.separated(
      key: ValueKey(state.query),
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(
        UiConstants.pagePadding,
        UiConstants.spaceSm,
        UiConstants.pagePadding,
        UiConstants.spaceXxl,
      ),
      itemCount: state.results.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: UiConstants.spaceSm),
      itemBuilder: (context, index) {
        if (index == state.results.length) return _ResultsFooter(state: state);

        final work = state.results[index];
        return WorkResultCard(
          work: work,
          onTap: () => context.push('/work/${work.id}'),
        );
      },
    );
  }

  bool _hasActiveFilters(SearchState state) => _activeFilterCount(state) > 0;
}

int _activeFilterCount(SearchState state) {
  final filters = state.filters;
  if (filters == null) return 0;
  var count = filters.advanced.length;
  if (filters.rating != null) count++;
  if (filters.completionStatus != null) count++;
  if (filters.minWords != null || filters.maxWords != null) count++;
  if (filters.sortColumn != '_score' || filters.sortDirection != 'desc') {
    count++;
  }
  return count;
}

/// Campo de búsqueda con limpieza y filtros.
///
/// Sólo el botón de limpiar escucha el texto y sólo el botón de filtros
/// escucha los filtros: el `TextField` no se reconstruye al teclear ni al
/// recibir resultados.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onFilters,
    required this.onSaved,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onSaved;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        UiConstants.pagePadding,
        UiConstants.spaceMd,
        UiConstants.pagePadding,
        UiConstants.spaceSm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Search',
                  style: Theme.of(context).textTheme.displayMedium,
                ),
              ),
              TextButton.icon(
                onPressed: onSaved,
                icon: const Icon(Icons.bookmarks_outlined, size: 18),
                label: const Text('Saved searches'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.search,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  decoration: InputDecoration(
                    hintText: 'Title, tag or AO3 link',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _ClearButton(
                      controller: controller,
                      onClear: onClear,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: UiConstants.spaceSm),
              _FilterButton(onFilters: onFilters),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.controller, required this.onClear});

  final TextEditingController controller;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => value.text.isEmpty
          ? const SizedBox.shrink()
          : IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded),
              onPressed: onClear,
            ),
    );
  }
}

class _FilterButton extends ConsumerWidget {
  const _FilterButton({required this.onFilters});

  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(searchProvider.select(_activeFilterCount));
    return Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      child: IconButton.filledTonal(
        tooltip: 'Filters',
        onPressed: onFilters,
        icon: const Icon(Icons.tune_rounded),
        style: IconButton.styleFrom(
          minimumSize: const Size.square(UiConstants.minTapTarget),
        ),
      ),
    );
  }
}

/// Resumen de los filtros aplicados, para no tener que abrir la hoja para
/// recordarlos.
class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.filters, required this.onRemove});

  final SearchFilters filters;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: UiConstants.pagePadding,
        ),
        children: [
          for (final label in _labels(filters))
            Padding(
              padding: const EdgeInsets.only(right: UiConstants.spaceSm),
              child: InputChip(
                label: Text(label),
                onDeleted: onRemove,
                deleteIcon: const Icon(Icons.edit_outlined, size: 16),
                deleteButtonTooltipMessage: 'Edit filters',
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  List<String> _labels(SearchFilters filters) {
    final labels = [
      for (final item in filters.advanced.entries) '${item.key}: ${item.value}',
    ];
    for (final rating in SearchRating.values) {
      if (rating.id == filters.rating) {
        labels.add(rating.label);
      }
    }
    if (filters.completionStatus case final completed?) {
      labels.add(completed ? 'Complete' : 'In progress');
    }
    if (filters.minWords != null || filters.maxWords != null) {
      labels.add('Words ${filters.minWords ?? 0}–${filters.maxWords ?? '∞'}');
    }
    final sort = SearchSort.fromColumn(filters.sortColumn);
    if (sort != SearchSort.bestMatch || filters.sortDirection != 'desc') {
      labels.add('${sort.label} ${filters.sortDirection == 'asc' ? '↑' : '↓'}');
    }
    return labels;
  }
}

/// Estado en reposo: historial real y un atajo para escribir.
class _IdleState extends ConsumerWidget {
  const _IdleState({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(searchHistoryProvider);
    final theme = context.theme;

    return historyAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const AppEmptyView(
        icon: Icons.search_rounded,
        title: 'Search AO3',
        message: 'Look for works by title, fandom, author or tag.',
      ),
      data: (history) {
        if (history.isEmpty) {
          return const AppEmptyView(
            icon: Icons.search_rounded,
            title: 'Search AO3',
            message:
                'Type a fandom, an author or a tag to start looking for works.',
          );
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: UiConstants.spaceXxl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                UiConstants.pagePadding,
                UiConstants.spaceMd,
                UiConstants.pagePadding,
                UiConstants.spaceSm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent searches',
                      style: AppTypography.display(
                        fontSize: 22,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(searchProvider.notifier).clearHistory(),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
            for (final entry in history.take(12))
              _HistoryTile(entry: entry, onSelected: onSelected),
          ],
        );
      },
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({required this.entry, required this.onSelected});

  final SearchHistoryEntity entry;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(searchProvider.notifier);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: context.colorScheme.primaryContainer,
        child: Icon(
          Icons.history_rounded,
          color: context.colorScheme.onPrimaryContainer,
          size: 20,
        ),
      ),
      title: Text(entry.query, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        TextUtils.timeAgo(entry.timestamp),
        style: context.theme.textTheme.bodySmall,
      ),
      trailing: IconButton(
        tooltip: 'Remove from history',
        icon: const Icon(Icons.close_rounded, size: 18),
        onPressed: () => notifier.removeHistoryEntry(entry.id),
      ),
      onTap: () => onSelected(entry.query),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return AppEmptyView(
      icon: Icons.search_off_rounded,
      title: 'No results for "$query"',
      message: 'Try fewer words, a different fandom or the filters panel.',
    );
  }
}

/// Pie de la lista: indica si hay más resultados y cargando evita un spinner a
/// pantalla completa.
class _ResultsFooter extends StatelessWidget {
  const _ResultsFooter({required this.state});

  final SearchState state;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: UiConstants.spaceLg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!state.canLoadMore) {
      return Padding(
        padding: const EdgeInsets.only(top: UiConstants.spaceLg),
        child: Center(
          child: Text(
            '${state.results.length} of ${TextUtils.formatNumber(state.totalResults)} works',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: UiConstants.spaceSm);
  }
}
