import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/errors/exceptions.dart';
import '../../../core/utils/text_utils.dart';
import '../../../data/datasources/remote/ao3_catalog.dart';
import '../../providers/database_provider.dart';
import '../../widgets/common/app_states.dart';

// Keep recently visited indexes briefly, without crawling adjacent pages.
final catalogProvider = FutureProvider.autoDispose.family<CatalogPage, String>((
  ref,
  path,
) async {
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 5), link.close);
  ref.onDispose(timer.cancel);
  try {
    return await ref.read(ao3RemoteDataSourceProvider).catalog(path);
  } catch (_) {
    link.close();
    rethrow;
  }
});

class CatalogPageView extends ConsumerStatefulWidget {
  const CatalogPageView({
    super.key,
    this.medium,
    this.fandom,
    this.tags = false,
    this.initialType = CatalogType.tag,
  });
  final CatalogType initialType;
  final String? medium;
  final String? fandom;
  final bool tags;

  @override
  ConsumerState<CatalogPageView> createState() => _CatalogState();
}

class _CatalogState extends ConsumerState<CatalogPageView> {
  late CatalogType type = widget.initialType;
  String query = '';
  String initial = '';
  int page = 1;
  bool alphabetical = false;
  final field = TextEditingController();

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  bool get categories => !widget.tags && widget.medium == null;

  String get path => widget.tags
      ? tagIndexPath(type, page, query: query, alphabetical: alphabetical)
      : widget.medium ?? '/media';

  void filter(String text) => setState(() {
    query = text.trim();
    page = 1;
  });

  void select(CatalogEntry entry) {
    FocusScope.of(context).unfocus();
    if (categories) {
      context.push(
        Uri(
          path: '/fandoms',
          queryParameters: {'medium': entry.path},
        ).toString(),
      );
      return;
    }
    context.push(
      Uri(
        path: '/catalog-works',
        queryParameters: {
          'type': widget.tags ? type.name : CatalogType.fandom.name,
          'name': entry.name,
          if (widget.fandom != null) 'fandom': widget.fandom!,
        },
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = catalogProvider(path);
    final result = ref.watch(provider);
    final title = widget.tags
        ? (type == CatalogType.fandom ? 'All fandoms' : 'Tags')
        : categories
        ? 'Fandoms'
        : Uri.decodeComponent(
            widget.medium!.split('/')[2],
          ).replaceAll('*a*', '&');
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Refresh index',
            onPressed: result.isLoading ? null : () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (categories)
              ListTile(
                leading: const Icon(Icons.public_rounded),
                title: const Text('All fandoms'),
                subtitle: const Text('Browse across all media'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/tags?type=fandom'),
              ),
            if (widget.tags) ...[
              if (widget.fandom != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Combine a tag with ${widget.fandom}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final choice in CatalogType.values.where(
                      (t) => t != CatalogType.fandom || widget.fandom == null,
                    ))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(choice.label),
                          selected: type == choice,
                          onSelected: (_) => setState(() {
                            type = choice;
                            page = 1;
                            query = '';
                            field.clear();
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (!categories)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: field,
                        textInputAction: TextInputAction.search,
                        onChanged: widget.tags ? null : filter,
                        onSubmitted: filter,
                        decoration: InputDecoration(
                          hintText: widget.tags
                              ? 'Search ${type.label.toLowerCase()}'
                              : 'Filter fandoms',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              field.clear();
                              filter('');
                            },
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: alphabetical ? 'Sort by popularity' : 'Sort A–Z',
                      icon: Icon(
                        alphabetical ? Icons.sort_by_alpha : Icons.trending_up,
                      ),
                      onPressed: () => setState(() {
                        alphabetical = !alphabetical;
                        page = 1;
                      }),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: result.when(
                skipLoadingOnRefresh: false,
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorView(
                  error: error is AppException ? error.message : error,
                  onRetry: () => ref.invalidate(provider),
                ),
                data: buildIndex,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildIndex(CatalogPage index) {
    final medium = !widget.tags && !categories;
    final term = query.toLowerCase();
    final rows = medium
        ? index.entries
              .where(
                (e) =>
                    (initial.isEmpty || initial == e.initial) &&
                    e.name.toLowerCase().contains(term),
              )
              .toList()
        : index.entries;
    if (medium && !alphabetical) {
      rows.sort((a, b) => b.count.compareTo(a.count));
    }
    final letters = medium
        ? {'', ...index.entries.map((e) => e.initial)}.toList()
        : <String>[];
    return Column(
      children: [
        if (medium)
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: letters.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(i == 0 ? 'All' : letters[i]),
                  selected: initial == letters[i],
                  onSelected: (_) => setState(() => initial = letters[i]),
                ),
              ),
            ),
          ),
        if (!categories)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.tags ? type.label : '${rows.length} fandoms',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(
                  alphabetical
                      ? 'A–Z'
                      : widget.tags
                      ? 'Most used'
                      : 'Most works',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('No matches'))
              : ListView.builder(
                  key: ValueKey((path, initial, alphabetical, query)),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final entry = rows[i];
                    return ListTile(
                      leading: categories
                          ? const Icon(Icons.folder_outlined)
                          : null,
                      title: Text(entry.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!categories)
                            Text(
                              TextUtils.formatNumber(entry.count),
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => select(entry),
                    );
                  },
                ),
        ),
        if (widget.tags && (page > 1 || index.hasNext))
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Previous page',
                onPressed: page > 1 ? () => setState(() => page--) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Text('Page $page'),
              IconButton(
                tooltip: 'Next page',
                onPressed: index.hasNext ? () => setState(() => page++) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
      ],
    );
  }
}
