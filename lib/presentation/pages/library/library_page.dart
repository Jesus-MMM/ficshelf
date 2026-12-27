import 'package:flutter/material.dart';
import '../../providers/favorite_updates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/errors/result.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../domain/entities/bookmark_entity.dart';
import '../../../domain/entities/library_item_entity.dart';
import '../../providers/library_provider.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/skeletons.dart';
import '../../widgets/work/work_result_card.dart';

/// Definición de una sección de la biblioteca.
///
/// Las estanterías se declaran con su clave real ([ShelfTypeEntity]) en vez de
/// con cadenas sueltas, para que no sea posible volver a pedir "todas las
/// obras" por accidente al abrir una sección.
class LibrarySection {
  const LibrarySection({
    required this.title,
    required this.icon,
    required this.color,
    required this.description,
    this.shelf,
    this.isFavorites = false,
    this.isBookmarks = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String description;

  /// Estantería dentro de la biblioteca local; `null` para favoritos y
  /// bookmarks, que son datos de otro tipo.
  final ShelfTypeEntity? shelf;
  final bool isFavorites;
  final bool isBookmarks;

  String get path =>
      '/shelf/${shelf?.name ?? (isFavorites ? 'favorites' : 'bookmarks')}';

  /// Contador mostrado junto al nombre, cuando se puede calcular de antemano.
  int? countFrom(Map<ShelfTypeEntity, int> counts) =>
      shelf == null ? null : counts[shelf];
}

/// Secciones de la biblioteca, en el orden en que se usan más.
const librarySections = <LibrarySection>[
  LibrarySection(
    title: 'Favorites',
    icon: Icons.favorite_rounded,
    color: AppColors.favorite,
    description: 'Works you marked as favorite',
    isFavorites: true,
  ),
  LibrarySection(
    title: 'Bookmarks',
    icon: Icons.bookmark_rounded,
    color: AppColors.primary,
    description: 'Bookmarks on this device',
    isBookmarks: true,
  ),
  LibrarySection(
    title: 'Want to Read',
    icon: Icons.bookmark_add_outlined,
    color: AppColors.warning,
    description: 'Saved for later',
    shelf: ShelfTypeEntity.wantToRead,
  ),
  LibrarySection(
    title: 'Currently Reading',
    icon: Icons.auto_stories_outlined,
    color: AppColors.reading,
    description: 'What you are reading right now',
    shelf: ShelfTypeEntity.reading,
  ),
  LibrarySection(
    title: 'Reading List',
    icon: Icons.playlist_add_check_rounded,
    color: AppColors.planning,
    description: 'Planned for the future',
    shelf: ShelfTypeEntity.readingList,
  ),
  LibrarySection(
    title: 'On Hold',
    icon: Icons.pause_circle_outline_rounded,
    color: AppColors.paused,
    description: 'Paused, maybe one day',
    shelf: ShelfTypeEntity.onHold,
  ),
  LibrarySection(
    title: 'Completed',
    icon: Icons.check_circle_outline_rounded,
    color: AppColors.success,
    description: 'Finished works',
    shelf: ShelfTypeEntity.completed,
  ),
  LibrarySection(
    title: 'Dropped',
    icon: Icons.cancel_outlined,
    color: AppColors.dropped,
    description: 'You are not going back',
    shelf: ShelfTypeEntity.dropped,
  ),
];

/// Biblioteca: favoritos, bookmarks de AO3 y las estanterías locales.
class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(libraryCountsProvider).valueOrNull ?? const {};

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(libraryCountsProvider)
              ..invalidate(libraryItemsProvider)
              ..invalidate(favoritesProvider)
              ..invalidate(bookmarksProvider);
            final message = await ref.read(favoriteUpdatesProvider).check();
            if (context.mounted && message != null) {
              context.showSnackBar(message);
            }
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: UiConstants.spaceXxl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  UiConstants.pagePadding,
                  UiConstants.spaceLg,
                  UiConstants.pagePadding,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Library',
                        style: AppTypography.display(
                          fontSize: 28,
                          color: context.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Downloads',
                      icon: const Icon(Icons.download_done_rounded),
                      onPressed: () => context.push('/downloads'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final section in librarySections.take(2)) ...[
                      if (section.isBookmarks) const SizedBox(width: 12),
                      Expanded(
                        child: _Collection(
                          section: section,
                          count: section.isFavorites
                              ? ref.watch(favoritesProvider).valueOrNull?.length
                              : ref
                                    .watch(bookmarksProvider)
                                    .valueOrNull
                                    ?.length,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Text(
                  'Reading shelves',
                  style: context.theme.textTheme.headlineMedium,
                ),
              ),
              for (final section in librarySections.skip(2))
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    UiConstants.pagePadding,
                    0,
                    UiConstants.pagePadding,
                    UiConstants.spaceSm,
                  ),
                  child: ShelfTile(
                    section: section,
                    count: section.countFrom(counts) ?? 0,
                    onTap: () => context.push(section.path),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contenido de una sección concreta.
///
/// Cada sección consulta su propia fuente y su propio estado: favoritos,
/// bookmarks y estanterías no se mezclan nunca en la misma lista.
class ShelfPage extends ConsumerWidget {
  const ShelfPage({super.key, required this.section});

  final LibrarySection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (section.isFavorites) return const _FavoritesShelf();
    if (section.isBookmarks) return const _BookmarksShelf();
    return _ItemsShelf(section: section);
  }
}

class _FavoritesShelf extends ConsumerWidget {
  const _FavoritesShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: favorites.when(
        loading: () => const RowListSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(favoritesProvider),
        ),
        data: (works) {
          if (works.isEmpty) {
            return const AppEmptyView(
              icon: Icons.favorite_rounded,
              title: 'No favorites yet',
              message: 'Tap the heart on any work to keep it here.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(favoritesProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(UiConstants.pagePadding),
              itemCount: works.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: UiConstants.spaceSm),
              itemBuilder: (context, index) {
                final work = works[index];
                return WorkResultCard(
                  work: work,
                  onTap: () => context.push('/work/${work.id}'),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _BookmarksShelf extends ConsumerWidget {
  const _BookmarksShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarks = ref.watch(bookmarksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: bookmarks.when(
        loading: () => const RowListSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(bookmarksProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const AppEmptyView(
              icon: Icons.bookmark_rounded,
              title: 'No bookmarks',
              message: 'Save your position from the reader.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(bookmarksProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(UiConstants.pagePadding),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: UiConstants.spaceSm),
              itemBuilder: (context, index) =>
                  _BookmarkTile(bookmark: items[index]),
            ),
          );
        },
      ),
    );
  }
}

class _BookmarkTile extends ConsumerWidget {
  const _BookmarkTile({required this.bookmark});

  final BookmarkEntity bookmark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WorkSummaryTile(
      title: bookmark.workTitle ?? 'Work ${bookmark.workId}',
      subtitle: bookmark.tags.isEmpty ? null : bookmark.tags.join(' · '),
      leading: Icon(Icons.bookmark_rounded, color: context.colorScheme.primary),
      trailing: IconButton(
        tooltip: 'Remove bookmark',
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: () => _remove(context, ref),
      ),
      onTap: () {
        final parts = bookmark.id.split(':');
        if (parts.length == 4 && parts.first == 'position') {
          context.push(
            '/reader/${bookmark.workId}/${parts[2]}?offset=${parts[3]}',
          );
        } else {
          context.push('/work/${bookmark.workId}');
        }
      },
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(libraryRepositoryProvider)
        .removeBookmark(bookmark.id);
    if (!context.mounted) return;

    if (result is! Success<void>) {
      context.showSnackBar('Could not remove bookmark', isError: true);
      return;
    }
    ref.invalidate(bookmarksProvider);
    context.showSnackBar('Bookmark removed');
  }
}

class _ItemsShelf extends ConsumerWidget {
  const _ItemsShelf({required this.section});

  final LibrarySection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(libraryItemsProvider(section.shelf));

    return Scaffold(
      appBar: AppBar(title: Text(section.title)),
      body: items.when(
        loading: () => const RowListSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(libraryItemsProvider(section.shelf)),
        ),
        data: (entries) {
          if (entries.isEmpty) {
            return AppEmptyView(
              icon: section.icon,
              title: 'Nothing in ${section.title.toLowerCase()}',
              message: 'Add works to this shelf from their detail page.',
              actionLabel: 'Search works',
              onAction: () => context.go('/search'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(libraryItemsProvider(section.shelf)),
            child: ListView.separated(
              padding: const EdgeInsets.all(UiConstants.pagePadding),
              itemCount: entries.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: UiConstants.spaceSm),
              itemBuilder: (context, index) =>
                  _LibraryItemTile(item: entries[index]),
            ),
          );
        },
      ),
    );
  }
}

class _LibraryItemTile extends ConsumerWidget {
  const _LibraryItemTile({required this.item});

  final LibraryItemEntity item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WorkSummaryTile(
      title: item.workTitle ?? 'Work ${item.workId}',
      subtitle: item.author,
      trailing: IconButton(
        tooltip: 'Remove from shelf',
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: () => _remove(context, ref),
      ),
      onTap: () => context.push('/work/${item.workId}'),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(libraryRepositoryProvider)
        .removeFromLibrary(item.id);
    if (!context.mounted) return;

    if (result is! Success<void>) {
      context.showSnackBar('Could not remove from shelf', isError: true);
      return;
    }
    ref
      ..invalidate(libraryItemsProvider(item.shelf))
      ..invalidate(libraryCountsProvider);
    context.showSnackBar('Removed from shelf');
  }
}

/// Tarjeta de una sección de la biblioteca, con su recuento cuando se conoce.
class ShelfTile extends StatelessWidget {
  const ShelfTile({
    super.key,
    required this.section,
    required this.onTap,
    this.count,
  });

  final LibrarySection section;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final accent = theme.brightness == Brightness.dark
        ? Color.lerp(section.color, Colors.white, .44)!
        : section.color;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
          ),
          child: Icon(section.icon, color: accent, size: 22),
        ),
        title: Text(section.title, style: theme.textTheme.titleSmall),
        subtitle: Text(section.description, style: theme.textTheme.bodySmall),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count != null && count! > 0)
              Text(
                '$count',
                style: theme.textTheme.labelLarge?.copyWith(color: accent),
              ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Collection extends StatelessWidget {
  const _Collection({required this.section, required this.count});
  final LibrarySection section;
  final int? count;
  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final color = section.isFavorites ? scheme.primary : scheme.tertiary;
    return Material(
      color: Color.alphaBlend(color.withValues(alpha: .14), scheme.surface),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(section.path),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(section.icon, color: color),
                  const Spacer(),
                  Text(
                    count?.toString() ?? '–',
                    style: context.theme.textTheme.titleMedium?.copyWith(
                      color: color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(section.title, style: context.theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
