import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/theme/colors.dart';
import '../../providers/search_provider.dart';
import '../../widgets/search/filter_dialog.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200) {
      ref.read(searchProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search works, fandoms, authors...',
            border: InputBorder.none,
            filled: true,
            fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchCtrl.clear();
                      ref.read(searchProvider.notifier).search('');
                    },
                  )
                : null,
          ),
          onChanged: (query) {
            ref.read(searchProvider.notifier).debouncedSearch(query);
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const FilterDialog(),
            ),
          ),
        ],
      ),
      body: state.query.isEmpty
          ? _buildEmptyState()
          : state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.results.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off, size: 64, color: colorScheme.onSurfaceVariant),
                          const SizedBox(height: 16),
                          Text(
                            // Distinguir vacío real de error: antes un fallo
                            // (p. ej. Cloudflare) se mostraba como "sin
                            // resultados" y nadie se enteraba del motivo.
                            state.error ?? 'No results found',
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          if (state.error != null) ...[
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: () => ref.read(searchProvider.notifier).search(state.query),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: state.results.length + (state.isLoading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= state.results.length) {
                          return const Center(child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ));
                        }
                        final work = state.results[index];
                        // Delay por índice acotado: con 50ms*i, al hacer scroll
                        // los ítems de las páginas 2+ tardaban segundos en aparecer.
                        return _WorkSearchTile(work: work).animate().fadeIn(
                          delay: Duration(milliseconds: 30 * (index % 10)),
                        );
                      },
                    ),
    );
  }

  Widget _buildEmptyState() {
    return FutureBuilder(
      future: ref.read(searchProvider.notifier).getSearchHistory(),
      builder: (context, snapshot) {
        final history = snapshot.data ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (history.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Recent Searches', style: Theme.of(context).textTheme.titleMedium),
                    TextButton(
                      onPressed: () => ref.read(searchProvider.notifier).clearHistory(),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
              ...history.take(10).map((h) => ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(h.query),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      _searchCtrl.text = h.query;
                      ref.read(searchProvider.notifier).search(h.query);
                    },
                  )),
            ],
            const SizedBox(height: 32),
            Text('Popular Fandoms', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                'Harry Potter', 'Marvel', 'DC', 'Sherlock',
                'My Hero Academia', 'Star Wars', 'Supernatural',
                'Doctor Who', '动漫', 'BTS'
              ].map((fandom) => ActionChip(
                    label: Text(fandom),
                    onPressed: () {
                      _searchCtrl.text = fandom;
                      ref.read(searchProvider.notifier).search(fandom);
                    },
                  )).toList(),
            ),
          ],
        );
      },
    );
  }
}

class _WorkSearchTile extends StatelessWidget {
  final dynamic work;

  const _WorkSearchTile({required this.work});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/work/${work.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                work.title ?? 'Untitled',
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                'by ${work.authors?.join(', ') ?? 'Unknown'}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (work.summary != null && work.summary.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  TextUtils.stripHtml(work.summary!),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (work.rating != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (TextUtils.ratingColor(work.rating) ?? AppColors.primary).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          work.rating!,
                          style: TextStyle(
                            fontSize: 11,
                            color: TextUtils.ratingColor(work.rating) ?? AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    if (work.complete != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (work.complete ? AppColors.success : AppColors.warning).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          work.complete ? 'Complete' : 'Ongoing',
                          style: TextStyle(
                            fontSize: 11,
                            color: work.complete ? AppColors.success : AppColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(width: 12),
                    _StatItem(icon: Icons.book, value: TextUtils.formatWordCount(work.words ?? 0)),
                    const SizedBox(width: 8),
                    _StatItem(icon: Icons.favorite, value: TextUtils.formatNumber(work.kudos ?? 0)),
                    const SizedBox(width: 8),
                    _StatItem(icon: Icons.description, value: '${work.nchapters ?? 0}'),
                  ],
                ),
              ),
              if ((work.fandoms ?? []).isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 28,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: (work.fandoms as List).length > 3 ? 3 : (work.fandoms as List).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        work.fandoms[i],
                        style: TextStyle(fontSize: 11, color: colorScheme.onTertiaryContainer),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String value;

  const _StatItem({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 3),
        Text(value, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
