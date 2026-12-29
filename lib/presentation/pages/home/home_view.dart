import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/errors/result.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/reading_history_entity.dart';
import '../../../domain/entities/work_entity.dart';
import '../../providers/auth_provider.dart';
import '../../providers/history_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/session_setup_provider.dart';
import '../../providers/webview_provider.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/responsive_content.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/skeletons.dart';
import '../../widgets/work/work_card.dart';
import '../../widgets/work/work_result_card.dart';

/// Contenido de Inicio, separado de la página para que esqueleto, error y
/// datos sean tres estados equivalentes y no tres ramas del mismo `build`.
class HomeView extends ConsumerWidget {
  const HomeView({super.key, required this.state});

  final HomeState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(isAuthenticatedProvider);

    // Sin sesión y sin datos no tiene sentido un "estado vacío de biblioteca":
    // lo útil es poder entrar. Con sesión, el camino es buscar.
    if (state.isEmpty) {
      return isAuthenticated
          ? _EmptyLibrary(onSearch: () => context.go('/search'))
          : ListView(
              children: [
                const _Greeting(isAuthenticated: false),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    color: context.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Find your next read',
                            style: context.theme.textTheme.displayMedium
                                ?.copyWith(
                                  color: context.colorScheme.onPrimaryContainer,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Search by title, fandom or author, or paste a link to an AO3 work.',
                            style: context.theme.textTheme.bodyMedium?.copyWith(
                              color: context.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => context.go('/search'),
                            icon: const Icon(Icons.search),
                            label: const Text('Search AO3'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: _SignInBanner(),
                ),
              ],
            );
    }

    final suggestions =
        ref.watch(recommendationsProvider).valueOrNull ?? const <WorkEntity>[];
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ResponsiveContent(
            child: _Greeting(isAuthenticated: isAuthenticated),
          ),
        ),
        if (state.continueReading.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Continue reading',
              actionLabel: 'See all',
              onAction: () => context.go('/history'),
              padding: const EdgeInsets.fromLTRB(
                UiConstants.pagePadding,
                UiConstants.sectionPadding,
                UiConstants.pagePadding,
                UiConstants.spaceMd,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ResponsiveContent(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: UiConstants.pagePadding,
                ),
                child: Column(
                  children: [
                    for (final entry in state.continueReading.take(3)) ...[
                      _ContinueReadingItem(
                        entry: entry,
                        featured: entry == state.continueReading.first,
                      ),
                      const SizedBox(height: UiConstants.spaceSm),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
        if (state.continueReading.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _QuickActions(),
            ),
          ),
        if (state.favorites.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Favorites',
              actionLabel: 'Library',
              onAction: () => context.go('/library'),
              padding: const EdgeInsets.fromLTRB(
                UiConstants.pagePadding,
                UiConstants.sectionPadding,
                UiConstants.pagePadding,
                UiConstants.spaceMd,
              ),
            ),
          ),
          SliverToBoxAdapter(child: _FavoritesRail(works: state.favorites)),
        ],
        if (suggestions.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Based on your favorites',
              subtitle: 'Unread works from your saved cache',
              padding: EdgeInsets.all(16),
            ),
          ),
          SliverToBoxAdapter(child: _FavoritesRail(works: suggestions)),
        ],
        if (state.recentHistory.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Recently read',
              padding: EdgeInsets.fromLTRB(
                UiConstants.pagePadding,
                UiConstants.sectionPadding,
                UiConstants.pagePadding,
                UiConstants.spaceMd,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ResponsiveContent(
              child: Column(
                children: [
                  for (final entry in state.recentHistory.take(6)) ...[
                    _RecentItem(entry: entry),
                    const SizedBox(height: UiConstants.spaceSm),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (!isAuthenticated)
          const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.all(16), child: _SignInBanner()),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: UiConstants.spaceXl)),
      ],
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting({required this.isAuthenticated});

  final bool isAuthenticated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final access = ref.watch(accessProvider).status;
    final setupFailed =
        ref.watch(sessionSetupProvider).status == SessionSetupStatus.error;
    final connected = !setupFailed && access == Ao3Access.available;
    final checking = !setupFailed && access == Ao3Access.checking;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        UiConstants.pagePadding,
        UiConstants.spaceLg,
        UiConstants.spaceSm,
        0,
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/images/logo.png',
            width: 32,
            height: 32,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('FicShelf', style: theme.textTheme.displayMedium),
          ),
          IconButton(
            tooltip: connected
                ? 'AO3 connected'
                : checking
                ? 'Checking AO3…'
                : 'Confirm AO3 manually',
            onPressed: () => context.push('/cloudflare-gate'),
            icon: Icon(
              connected
                  ? Icons.cloud_done_rounded
                  : checking
                  ? Icons.cloud_queue_rounded
                  : Icons.cloud_off_rounded,
              color: connected
                  ? context.palette.success
                  : checking
                  ? context.palette.info
                  : context.palette.warning,
            ),
          ),
          IconButton.filledTonal(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Downloads',
            onPressed: () => context.push('/downloads'),
          ),
          IconButton(
            icon: Icon(
              isAuthenticated
                  ? Icons.account_circle
                  : Icons.person_outline_rounded,
            ),
            tooltip: 'Profile',
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
    );
  }
}

/// Aviso de sesión: sólo aparece si el usuario no ha iniciado sesión.
class _SignInBanner extends StatelessWidget {
  const _SignInBanner();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Card(
      color: context.colorScheme.primaryContainer.withValues(alpha: 0.45),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(UiConstants.cardPadding),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sign in to AO3', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    'Access works for registered readers',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: UiConstants.spaceMd),
            FilledButton.tonal(
              onPressed: () => context.push('/login'),
              child: const Text('Sign in'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Atajos a las tres secciones que más se usan.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickAction(
            icon: Icons.search_rounded,
            label: 'Search',
            onTap: () => context.go('/search'),
          ),
        ),
        const SizedBox(width: UiConstants.spaceMd),
        Expanded(
          child: _QuickAction(
            icon: Icons.local_library_outlined,
            label: 'Library',
            onTap: () => context.go('/library'),
          ),
        ),
        const SizedBox(width: UiConstants.spaceMd),
        Expanded(
          child: _QuickAction(
            icon: Icons.download_outlined,
            label: 'Downloads',
            onTap: () => context.push('/downloads'),
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: UiConstants.spaceMd,
            horizontal: UiConstants.spaceSm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(height: UiConstants.spaceXs),
              Text(
                label,
                style: theme.textTheme.labelMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueReadingItem extends ConsumerWidget {
  const _ContinueReadingItem({required this.entry, required this.featured});
  final bool featured;

  final ReadingHistoryEntity entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ContinueReadingCard(
      featured: featured,
      workId: entry.workId,
      workTitle: entry.workTitle,
      chapterNumber: entry.chapterNumber,
      lastReadAt: entry.lastReadAt,
      onTap: () =>
          context.push('/reader/${entry.workId}/${entry.chapterNumber}'),
      onRemove: () => _remove(context, ref),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(historyRepositoryProvider)
        .deleteReadingEntry(entry.id);
    if (!context.mounted) return;

    if (result is Failure<void>) {
      context.showSnackBar('Could not remove this entry', isError: true);
      return;
    }
    ref
      ..invalidate(readingHistoryProvider)
      ..invalidate(continueReadingProvider)
      ..invalidate(homeProvider);
    context.showSnackBar('Removed from history');
  }
}

class _FavoritesRail extends StatelessWidget {
  const _FavoritesRail({required this.works});

  final List<WorkEntity> works;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: RailMetrics.cardHeight(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: UiConstants.pagePadding,
        ),
        itemCount: works.length,
        separatorBuilder: (_, _) => const SizedBox(width: UiConstants.spaceMd),
        itemBuilder: (context, index) {
          final work = works[index];
          return WorkRailCard(
            work: work,
            onTap: () => context.push('/work/${work.id}'),
          );
        },
      ),
    );
  }
}

class _RecentItem extends StatelessWidget {
  const _RecentItem({required this.entry});

  final ReadingHistoryEntity entry;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final isCompleted = entry.completed;
    return WorkSummaryTile(
      title: entry.workTitle ?? 'Work ${entry.workId}',
      subtitle: 'Chapter ${entry.chapterNumber}',
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isCompleted
              ? context.palette.success.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
        ),
        child: Icon(
          isCompleted ? Icons.check_rounded : Icons.menu_book_outlined,
          size: 20,
          color: isCompleted
              ? context.palette.success
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      meta: Text(
        TextUtils.timeAgo(entry.lastReadAt),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: () =>
          context.push('/reader/${entry.workId}/${entry.chapterNumber}'),
    );
  }
}

/// Estado inicial: la biblioteca está vacía, así que el camino útil es buscar.
class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: UiConstants.spaceXl),
      children: [
        AppEmptyView(
          icon: Icons.local_library_outlined,
          title: 'Your library is empty',
          message:
              'Search AO3 and mark works as favorite to find them here, together with your '
              'reading history.',
          actionLabel: 'Search works',
          onAction: onSearch,
        ),
      ],
    );
  }
}
