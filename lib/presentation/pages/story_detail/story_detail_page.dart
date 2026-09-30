import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/theme/colors.dart';
import '../../providers/work_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/history_provider.dart';
import '../../widgets/work/tag_chip.dart';
import '../../widgets/work/work_stats_row.dart';
import '../../widgets/common/glassmorphism_card.dart';

class StoryDetailPage extends ConsumerWidget {
  final int workId;
  const StoryDetailPage({super.key, required this.workId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workAsync = ref.watch(workDetailsProvider(workId));
    final progressAsync = ref.watch(readingProgressProvider(workId));
    final favAsync = ref.watch(isFavoriteProvider(workId));
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: workAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (work) => CustomScrollView(
          slivers: [
            _SliverAppBar(work: work, colorScheme: colorScheme),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    progressAsync.when(
                      data: (progress) {
                        if (progress != null && !progress.completed) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: GlassmorphismCard(
                              child: ListTile(
                                leading: const Icon(Icons.play_circle_fill, color: AppColors.primary),
                                title: const Text('Continue Reading'),
                                subtitle: Text('Chapter ${progress.chapterNumber}'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => context.push('/reader/$workId/${progress.chapterNumber}'),
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                      loading: () => const SizedBox.shrink(),
                      error: (_, _) => const SizedBox.shrink(),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => context.push('/reader/$workId/1'),
                            icon: const Icon(Icons.menu_book),
                            label: const Text('Start Reading'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        favAsync.when(
                          data: (isFav) => IconButton.filled(
                            onPressed: () {
                              if (isFav) {
                                ref.read(libraryRepositoryProvider).removeFavorite(workId);
                              } else {
                                ref.read(libraryRepositoryProvider).addFavorite(workId);
                              }
                              ref.invalidate(isFavoriteProvider(workId));
                            },
                            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
                            style: IconButton.styleFrom(
                              backgroundColor: colorScheme.primaryContainer,
                              foregroundColor: isFav ? AppColors.secondary : colorScheme.onPrimaryContainer,
                            ),
                          ),
                          loading: () => const SizedBox.shrink(),
                          error: (_, _) => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('Summary', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    if (work.summary != null && work.summary!.isNotEmpty)
                      Text(
                        TextUtils.stripHtml(work.summary!),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    const SizedBox(height: 24),
                    Text('Tags', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (work.rating != null)
                          TagChip(label: work.rating!, color: TextUtils.ratingColor(work.rating)),
                        if (work.complete) const TagChip(label: 'Complete', color: AppColors.success),
                        if (!work.complete) const TagChip(label: 'In Progress', color: AppColors.warning),
                        if (work.language != null)
                          TagChip(label: work.language!, color: AppColors.info),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (work.fandoms.isNotEmpty)
                      _TagSection(title: 'Fandoms', tags: work.fandoms),
                    if (work.relationships.isNotEmpty)
                      _TagSection(title: 'Relationships', tags: work.relationships),
                    if (work.characters.isNotEmpty)
                      _TagSection(title: 'Characters', tags: work.characters),
                    if (work.tags.isNotEmpty)
                      _TagSection(title: 'Additional Tags', tags: work.tags),
                    const SizedBox(height: 24),
                    Text('Stats', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    WorkStatsRow(work: work),
                    const SizedBox(height: 24),
                    Text('Chapters (${work.nchapters})', style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
              ),
                ],
              ),
            ),
            // Lista de capítulos perezosa: antes se construían TODOS los ListTiles
            // (obras con 100+ capítulos travaban el primer frame).
            SliverList.builder(
              itemCount: work.nchapters,
              itemBuilder: (context, i) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Text('${i + 1}', style: TextStyle(color: colorScheme.onPrimaryContainer)),
                ),
                title: Text('Chapter ${i + 1}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/reader/$workId/${i + 1}'),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

class _SliverAppBar extends StatelessWidget {
  final dynamic work;
  final ColorScheme colorScheme;

  const _SliverAppBar({required this.work, required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 280,
      floating: false,
      pinned: true,
      backgroundColor: colorScheme.surface,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: 0.8),
                AppColors.primary.withValues(alpha: 0.3),
                colorScheme.surface,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 80, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  work.title ?? 'Untitled',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10)],
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  'by ${work.authors?.join(', ') ?? 'Unknown'}',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.update, size: 14, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      TextUtils.timeAgo(work.dateUpdated ?? DateTime.now()),
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(width: 16),
                    const Icon(Icons.description, size: 14, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      '${work.nchapters ?? 1} ch',
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagSection extends StatelessWidget {
  final String title;
  final List<String> tags;

  const _TagSection({required this.title, required this.tags});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: tags.map((tag) => TagChip(label: tag)).toList(),
          ),
        ],
      ),
    );
  }
}
