import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/colors.dart';
import '../../../core/utils/text_utils.dart';
import '../../providers/home_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/glassmorphism_card.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/work/work_card.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeProvider);
    final isAuth = ref.watch(isAuthenticatedProvider);
    // final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FicShelf'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(homeProvider),
        child: homeAsync.when(
          loading: () => const HomeShimmer(),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (state) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!isAuth)
                GlassmorphismCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Sign in to AO3', style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text('Sync your bookmarks, subscriptions, and more',
                                  style: Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
                        ),
                        FilledButton(
                          onPressed: () => context.push('/login'),
                          child: const Text('Sign In'),
                        ),
                      ],
                    ),
                  ),
                ).animate().fadeIn().slideX(begin: -20),
              const SizedBox(height: 16),
              if (state.recentHistory.isNotEmpty) ...[
                _SectionHeader(title: 'Continue Reading', onSeeAll: () => context.push('/history')),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: state.recentHistory.length > 5 ? 5 : state.recentHistory.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final item = state.recentHistory[index];
                      return WorkCard(
                        title: item.workTitle ?? 'Unknown',
                        subtitle: 'Chapter ${item.chapterNumber}',
                        onTap: () => context.push('/reader/${item.workId}/${item.chapterNumber}'),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if (state.favorites.isNotEmpty) ...[
                _SectionHeader(title: 'Favorites', onSeeAll: () => context.push('/library')),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: state.favorites.length > 5 ? 5 : state.favorites.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final work = state.favorites[index];
                      return WorkCard(
                        title: work.title ?? 'Untitled',
                        subtitle: work.authors.isNotEmpty ? work.authors.first : 'Unknown',
                        onTap: () => context.push('/work/${work.id}'),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
              ],
              _SectionHeader(title: 'Recent History', onSeeAll: () => context.push('/history')),
              const SizedBox(height: 12),
              ...state.recentHistory.take(5).map((item) => ListTile(
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.history, color: AppColors.primary),
                    ),
                    title: Text(item.workTitle ?? 'Unknown Work', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('Chapter ${item.chapterNumber} · ${TextUtils.timeAgo(item.lastReadAt)}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/reader/${item.workId}/${item.chapterNumber}'),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            child: const Text('See All'),
          ),
      ],
    );
  }
}

class HomeShimmer extends StatelessWidget {
  const HomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ShimmerLoading(height: 80),
        const SizedBox(height: 24),
        ShimmerLoading(height: 30, width: 150),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => ShimmerLoading(width: 140, height: 200, borderRadius: 16),
          ),
        ),
        const SizedBox(height: 24),
        ShimmerLoading(height: 30, width: 150),
        const SizedBox(height: 12),
        ...List.generate(5, (_) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ShimmerLoading(height: 60, borderRadius: 12),
        )),
      ],
    );
  }
}
