import '../../../domain/entities/library_item_entity.dart';
import '../../../core/errors/result.dart';
import '../../providers/database_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/download_options.dart';
import '../../../data/database/app_database.dart';
import '../../../data/models/download_model.dart';
import '../library/library_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/reading_history_entity.dart';
import '../../../domain/entities/work_entity.dart';
import '../../providers/history_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/work_provider.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/responsive_content.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/common/stat_pill.dart';
import '../../widgets/work/tag_chip.dart';
import '../../widgets/work/work_badges.dart';
import '../../widgets/work/work_cover.dart';

/// Ficha de una obra.
///
/// Estructura pensada para decidir rápido y actuar: qué es, cuánto mide, dónde
/// se quedó la lectura y un único botón principal. Los detalles largos
/// (resumen y etiquetas) van debajo, y los capítulos en una lista perezosa para
/// que obras con 100+ capítulos no bloqueen el primer fotograma.
class StoryDetailPage extends ConsumerWidget {
  const StoryDetailPage({super.key, required this.workId});

  final int workId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workAsync = ref.watch(workDetailsProvider(workId));

    return Scaffold(
      body: workAsync.when(
        loading: () => const _DetailSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(workDetailsProvider(workId)),
        ),
        data: (work) => _DetailBody(work: work),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(readingProgressProvider(work.id));
    final progress = progressAsync.valueOrNull;

    return CustomScrollView(
      slivers: [
        _WorkAppBar(work: work),
        SliverToBoxAdapter(
          child: ResponsiveContent(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: UiConstants.pagePadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _WorkHeader(work: work),
                  const SizedBox(height: UiConstants.spaceLg),
                  _Actions(work: work, progress: progress),
                  if (progress != null && !progress.completed) ...[
                    const SizedBox(height: UiConstants.spaceLg),
                    _ContinueCard(progress: progress),
                  ],
                  const SizedBox(height: UiConstants.spaceXl),
                  _StatsGrid(work: work),
                  if (_summaryOf(work) case final summary?) ...[
                    const SizedBox(height: UiConstants.sectionPadding),
                    const SectionHeader(title: 'Summary'),
                    SelectableText(
                      summary,
                      style: context.theme.textTheme.bodyLarge?.copyWith(
                        height: 1.55,
                      ),
                    ),
                  ],
                  const SizedBox(height: UiConstants.sectionPadding),
                  _Tags(work: work),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SectionHeader(
            title: work.nchapters == 1 ? 'Chapter' : 'Chapters',
            subtitle:
                work.expectedChapters != null &&
                    work.expectedChapters! > work.nchapters
                ? 'Chapter ${work.nchapters} of about ${work.expectedChapters}'
                : null,
            padding: const EdgeInsets.fromLTRB(
              UiConstants.pagePadding,
              UiConstants.sectionPadding,
              UiConstants.pagePadding,
              UiConstants.spaceMd,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: UiConstants.pagePadding,
          ),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: UiConstants.maxContentWidth,
            sliver: _ChapterList(
              work: work,
              currentChapter: progress?.chapterNumber,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: UiConstants.spaceXxl)),
      ],
    );
  }

  String? _summaryOf(WorkEntity work) {
    final summary = work.summary;
    if (summary == null || summary.trim().isEmpty) return null;
    return TextUtils.stripHtml(summary);
  }
}

class _WorkAppBar extends ConsumerWidget {
  const _WorkAppBar({required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite =
        ref.watch(isFavoriteProvider(work.id)).valueOrNull ?? false;

    return SliverAppBar(
      pinned: true,
      expandedHeight: 0,
      title: Text(
        work.title ?? 'Untitled',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          tooltip: 'Save to shelf',
          icon: const Icon(Icons.playlist_add_rounded),
          onPressed: () async {
            final items = await ref.read(libraryItemsProvider(null).future);
            if (!context.mounted) return;
            final current = items
                .where(
                  (item) =>
                      item.workId == work.id &&
                      item.shelf != ShelfTypeEntity.favorites &&
                      item.shelf != ShelfTypeEntity.custom,
                )
                .firstOrNull;
            final choice = await showModalBottomSheet<LibrarySection>(
              context: context,
              showDragHandle: true,
              builder: (ctx) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final section in librarySections.where(
                      (s) => s.shelf != null,
                    ))
                      ListTile(
                        leading: Icon(section.icon, color: section.color),
                        title: Text(section.title),
                        selected: section.shelf == current?.shelf,
                        onTap: () => Navigator.pop(ctx, section),
                      ),
                  ],
                ),
              ),
            );
            if (choice == null || !context.mounted) return;
            final repo = ref.read(libraryRepositoryProvider);
            final result = current == null
                ? await repo.addToLibrary(
                    LibraryItemEntity(
                      id: 'shelf:${work.id}',
                      workId: work.id,
                      workTitle: work.title,
                      author: work.authors.firstOrNull,
                      complete: work.complete,
                      shelf: choice.shelf!,
                      addedAt: DateTime.now(),
                    ),
                  )
                : await repo.moveToShelf(current.id, choice.shelf!.name);
            if (!context.mounted) return;
            ref.invalidate(libraryItemsProvider);
            ref.invalidate(libraryCountsProvider);
            context.showSnackBar(
              result is Success<void>
                  ? 'Saved to ${choice.title}'
                  : 'Could not save work',
            );
          },
        ),
        IconButton(
          tooltip: 'Download for offline reading',
          icon: const Icon(Icons.download_outlined),
          onPressed: () async {
            final settings = ref.read(settingsProvider).valueOrNull;
            if (settings == null) {
              context.showSnackBar('Settings are loading. Try again.');
              return;
            }
            final choice = await showModalBottomSheet<String>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (_) => DownloadOptions(
                settings: settings,
                originalLanguage: work.language,
              ),
            );
            if (choice == null || !context.mounted) return;
            final language = choice.isEmpty ? null : choice;
            final item = ref
                .read(databaseProvider)
                .downloadsBox
                .get(AppDatabase.downloadKey(work.id, language));
            if (item == null ||
                item.totalChapters < work.nchapters ||
                item.status == DownloadStatus.paused ||
                item.status == DownloadStatus.failed) {
              ref
                  .read(downloadRepositoryProvider)
                  .downloadWork(work.id, targetLanguage: language);
            }
            context.push('/downloads');
          },
        ),
        IconButton(
          tooltip: 'Refresh work',
          icon: const Icon(Icons.refresh),
          onPressed: () async {
            try {
              final db = ref.read(databaseProvider);
              final fresh = await ref
                  .read(ao3RemoteDataSourceProvider)
                  .fetchWork(work.id);
              if (fresh.nchapters < 1) throw StateError('Missing chapters');
              await db.worksBox.put(work.id, fresh);
              if (context.mounted) ref.invalidate(workDetailsProvider(work.id));
            } catch (_) {
              if (context.mounted) {
                context.showSnackBar('Unable to refresh. Keeping saved copy.');
              }
            }
          },
        ),
        IconButton(
          tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
          onPressed: () => toggleFavorite(context, ref, work),
          icon: Icon(
            isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          ),
          color: isFavorite ? context.palette.favorite : null,
        ),
        const SizedBox(width: UiConstants.spaceXs),
      ],
    );
  }
}

class _WorkHeader extends StatelessWidget {
  const _WorkHeader({required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final authors = work.authors.isEmpty
        ? 'Unknown author'
        : work.authors.join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WorkCover(
              work: work,
              size: const Size(84, 112),
              radius: UiConstants.cardBorderRadius,
            ),
            const SizedBox(width: UiConstants.spaceLg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    work.title ?? 'Untitled',
                    style: AppTypography.display(
                      fontSize: 24,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: UiConstants.spaceXs),
                  Text(
                    'by $authors',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: UiConstants.spaceMd),
                  WorkBadgeRow(work: work, dense: false, showLanguage: true),
                ],
              ),
            ),
          ],
        ),
        if (work.warnings.isNotEmpty) ...[
          const SizedBox(height: UiConstants.spaceMd),
          _Warnings(warnings: work.warnings),
        ],
        if (work.dateUpdated case final updated?) ...[
          const SizedBox(height: UiConstants.spaceMd),
          Text(
            'Updated ${TextUtils.timeAgo(updated)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Las advertencias de AO3 son parte del contrato de la obra, no un adorno:
/// se muestran tal cual las devuelve AO3, sin recortarlas, para que nadie lea
/// algo que el autor marcó como tal.
class _Warnings extends StatelessWidget {
  const _Warnings({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final color = context.palette.warning;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(UiConstants.spaceMd),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: color),
              const SizedBox(width: UiConstants.spaceXs),
              Text(
                warnings.length == 1 ? 'Author warning' : 'Author warnings',
                style: theme.textTheme.labelLarge?.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: UiConstants.spaceXs),
          Text(warnings.join(' · '), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.work, required this.progress});

  final WorkEntity work;
  final ReadingHistoryEntity? progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final hasProgress = progress != null && !progress!.completed;
    final chapter = hasProgress ? progress!.chapterNumber : 1;
    final isFavorite =
        ref.watch(isFavoriteProvider(work.id)).valueOrNull ?? false;

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => context.push('/reader/${work.id}/$chapter'),
            icon: Icon(
              hasProgress ? Icons.play_arrow_rounded : Icons.menu_book_outlined,
            ),
            label: Text(
              hasProgress ? 'Continue ch. $chapter' : 'Start reading',
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(UiConstants.minTapTarget + 8),
            ),
          ),
        ),
        const SizedBox(width: UiConstants.spaceMd),
        Tooltip(
          message: isFavorite ? 'Remove from favorites' : 'Add to favorites',
          child: IconButton.filledTonal(
            onPressed: () => toggleFavorite(context, ref, work),
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavorite
                  ? context.palette.favorite
                  : theme.colorScheme.onSurfaceVariant,
            ),
            style: IconButton.styleFrom(
              minimumSize: const Size.square(UiConstants.minTapTarget + 8),
            ),
          ),
        ),
      ],
    );
  }
}

/// Alterna el favorito y confirma el resultado.
///
/// Vive fuera de los widgets porque los dos botones (barra y acciones) tienen
/// que comportarse igual, incluida la parte de no mostrar un mensaje de éxito
/// cuando la escritura falló.
Future<void> toggleFavorite(
  BuildContext context,
  WidgetRef ref,
  WorkEntity work,
) async {
  final nowFavorite = await ref.read(favoriteControllerProvider).toggle(work);
  if (!context.mounted) return;
  context.showSnackBar(switch (nowFavorite) {
    true => 'Added to favorites',
    false => 'Removed from favorites',
    _ => 'Could not update favorites',
  }, isError: nowFavorite == null);
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.progress});

  final ReadingHistoryEntity progress;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Card(
      elevation: 0,
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(
          Icons.play_circle_fill_rounded,
          color: theme.colorScheme.primary,
          size: 32,
        ),
        title: const Text('Continue reading'),
        subtitle: Text(
          'Chapter ${progress.chapterNumber} · ${TextUtils.timeAgo(progress.lastReadAt)}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(
          '/reader/${progress.workId}/${progress.chapterNumber}',
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context) {
    return ResponsiveColumns(
      columns: 2,
      spacing: UiConstants.spaceSm,
      children: [
        StatPill(
          icon: Icons.text_fields_rounded,
          value: TextUtils.formatWordCount(work.words),
          label: 'Words',
        ),
        StatPill(
          icon: Icons.download_outlined,
          value: TextUtils.formatNumber(work.bookmarks),
          label: 'Bookmarks',
        ),
        StatPill(
          icon: Icons.favorite_outline_rounded,
          value: TextUtils.formatNumber(work.kudos),
          label: 'Kudos',
        ),
        StatPill(
          icon: Icons.visibility_outlined,
          value: TextUtils.formatNumber(work.hits),
          label: 'Hits',
        ),
        StatPill(
          icon: Icons.chat_bubble_outline_rounded,
          value: TextUtils.formatNumber(work.comments),
          label: 'Comments',
        ),
        StatPill(
          icon: Icons.schedule_rounded,
          value: TextUtils.readingTime(work.words),
          label: 'Reading time',
        ),
      ],
    );
  }
}

class _Tags extends StatelessWidget {
  const _Tags({required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context) {
    final groups = <({String title, List<String> tags})>[
      (title: 'Fandoms', tags: work.fandoms),
      (title: 'Relationships', tags: work.relationships),
      (title: 'Characters', tags: work.characters),
      (title: 'Additional tags', tags: work.tags),
    ].where((group) => group.tags.isNotEmpty).toList();

    if (groups.isEmpty) {
      return Text(
        'No tags on this work',
        style: context.theme.textTheme.bodySmall?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          Text(group.title, style: context.theme.textTheme.titleSmall),
          const SizedBox(height: UiConstants.spaceSm),
          Wrap(
            spacing: UiConstants.spaceSm,
            runSpacing: UiConstants.spaceSm,
            children: [for (final tag in group.tags) TagChip(label: tag)],
          ),
          const SizedBox(height: UiConstants.spaceLg),
        ],
      ],
    );
  }
}

/// Lista perezosa de capítulos.
///
/// Obras con 100+ capítulos no instancian todas sus filas al abrir la ficha:
/// el `SliverList.builder` construye sólo las visibles dentro del
/// `CustomScrollView`.
class _ChapterList extends StatelessWidget {
  const _ChapterList({required this.work, required this.currentChapter});

  final WorkEntity work;
  final int? currentChapter;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    if (work.nchapters <= 0) {
      return SliverToBoxAdapter(
        child: Text(
          'AO3 did not report any chapters for this work',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final cardTheme = CardTheme.of(context);
    return DecoratedSliver(
      decoration: ShapeDecoration(
        color: cardTheme.color ?? theme.cardColor,
        shape:
            cardTheme.shape ??
            const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
      ),
      sliver: SliverList.builder(
        itemCount: work.nchapters,
        itemBuilder: (context, index) => _ChapterRow(
          number: index + 1,
          isCurrent: currentChapter == index + 1,
          onTap: () => context.push('/reader/${work.id}/${index + 1}'),
          showDivider: index != work.nchapters - 1,
        ),
      ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.number,
    required this.isCurrent,
    required this.onTap,
    required this.showDivider,
  });

  final int number;
  final bool isCurrent;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: isCurrent
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHigh,
            child: Text(
              '$number',
              style: theme.textTheme.labelMedium?.copyWith(
                color: isCurrent
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          title: Text(
            'Chapter $number',
            style: isCurrent
                ? theme.textTheme.titleSmall
                : theme.textTheme.bodyLarge,
          ),
          trailing: isCurrent
              ? Text(
                  'Reading',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
        if (showDivider)
          Divider(
            height: 1,
            indent: UiConstants.cardPadding * 2,
            color: theme.colorScheme.outlineVariant,
          ),
      ],
    );
  }
}

/// Esqueleto con la misma silueta que la ficha real, para que la transición
/// entre carga y datos no dé un salto de layout.
class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: ResponsiveContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: UiConstants.spaceMd),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerLoading(
                    width: 84,
                    height: 112,
                    borderRadius: UiConstants.cardBorderRadius,
                  ),
                  const SizedBox(width: UiConstants.spaceLg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        ShimmerLines(count: 3, height: 16),
                        SizedBox(height: UiConstants.spaceMd),
                        ShimmerLoading(
                          height: 24,
                          width: 180,
                          borderRadius: 12,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: UiConstants.spaceLg),
              const ShimmerLoading(height: 52, borderRadius: 16),
              const SizedBox(height: UiConstants.sectionPadding),
              const ResponsiveColumns(
                columns: 2,
                children: [
                  ShimmerLoading(height: 40, borderRadius: 12),
                  ShimmerLoading(height: 40, borderRadius: 12),
                  ShimmerLoading(height: 40, borderRadius: 12),
                  ShimmerLoading(height: 40, borderRadius: 12),
                ],
              ),
              const SizedBox(height: UiConstants.sectionPadding),
              const ShimmerLines(count: 4, height: 14),
              const SizedBox(height: UiConstants.sectionPadding),
              for (var i = 0; i < 6; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: UiConstants.spaceSm),
                  child: ShimmerLoading(height: 56, borderRadius: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
