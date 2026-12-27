import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/errors/result.dart';
import '../../../core/extensions/context_extensions.dart';

import '../../../domain/entities/reading_history_entity.dart';
import '../../providers/history_provider.dart';
import '../../providers/home_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/work/work_cover.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/skeletons.dart';

/// Historial de lectura.
///
/// Cada entrada es un capítulo leído, así que la pantalla se organiza por obra
/// y marca en cuál se quedó. Borrar todo es irreversible y va con
/// confirmación; borrar una entrada, no.
class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(readingHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          Consumer(
            builder: (context, ref, _) {
              final history = ref.watch(readingHistoryProvider).valueOrNull;
              return IconButton(
                tooltip: 'Clear history',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: history == null || history.isEmpty
                    ? null
                    : () => _clearAll(context, ref),
              );
            },
          ),
          const SizedBox(width: UiConstants.spaceXs),
        ],
      ),
      body: historyAsync.when(
        loading: () => const RowListSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(readingHistoryProvider),
        ),
        data: (history) {
          if (history.isEmpty) {
            return const AppEmptyView(
              icon: Icons.history_rounded,
              title: 'No reading history',
              message:
                  'Chapters you read are saved here so you can pick them up again.',
            );
          }
          return _HistoryList(history: history);
        },
      ),
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Clear reading history?',
      message:
          'All ${ref.read(readingHistoryProvider).valueOrNull?.length ?? 0} saved positions '
          'will be removed from this device. Downloaded chapters and your library are kept.',
      confirmLabel: 'Clear history',
    );
    if (!confirmed || !context.mounted) return;

    final result = await ref
        .read(historyRepositoryProvider)
        .clearReadingHistory();
    if (!context.mounted) return;

    if (result is! Success<void>) {
      context.showSnackBar('Could not clear history', isError: true);
      return;
    }
    ref
      ..invalidate(readingHistoryProvider)
      ..invalidate(continueReadingProvider)
      ..invalidate(homeProvider);
    context.showSnackBar('History cleared');
  }
}

class _HistoryList extends ConsumerWidget {
  const _HistoryList({required this.history});

  final List<ReadingHistoryEntity> history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(readingHistoryProvider),
      child: ListView.separated(
        padding: const EdgeInsets.all(UiConstants.pagePadding),
        itemCount: history.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: UiConstants.spaceSm),
        itemBuilder: (context, index) {
          if (index == history.length) {
            return Padding(
              padding: const EdgeInsets.only(top: UiConstants.spaceLg),
              child: Center(
                child: Text(
                  '${history.length} ${history.length == 1 ? 'entry' : 'entries'} · stored on this device',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }

          final entry = history[index];
          final date = entry.lastReadAt.toLocal();
          final start =
              index == 0 ||
              !DateUtils.isSameDay(
                date,
                history[index - 1].lastReadAt.toLocal(),
              );
          final now = DateTime.now();
          final label = DateUtils.isSameDay(date, now)
              ? 'Today'
              : DateUtils.isSameDay(
                  date,
                  DateTime(now.year, now.month, now.day - 1),
                )
              ? 'Yesterday'
              : MaterialLocalizations.of(context).formatMediumDate(date);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (start)
                Padding(
                  padding: EdgeInsets.only(
                    top: index == 0 ? 0 : 14,
                    bottom: 12,
                  ),
                  child: Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              Card(
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: BookArt(
                    id: entry.workId,
                    title: entry.workTitle,
                    size: const Size(42, 54),
                    radius: 9,
                  ),
                  title: Text(
                    entry.workTitle ?? 'Work ${entry.workId}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '${entry.completed ? '✓ ' : ''}Chapter ${entry.chapterNumber} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove from history',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => _remove(context, ref, entry),
                  ),
                  onTap: () => context.push(
                    '/reader/${entry.workId}/${entry.chapterNumber}',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    ReadingHistoryEntity entry,
  ) async {
    final result = await ref
        .read(historyRepositoryProvider)
        .deleteReadingEntry(entry.id);
    if (!context.mounted) return;

    if (result is! Success<void>) {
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
