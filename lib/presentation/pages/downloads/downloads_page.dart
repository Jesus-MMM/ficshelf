import 'package:open_file/open_file.dart';
import '../../widgets/work/work_cover.dart';
import '../../../core/constants/translation_constants.dart';
import '../../providers/history_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/errors/result.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/colors.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/download_entity.dart';
import '../../providers/download_provider.dart';
import '../../widgets/common/app_sheet.dart';
import '../../widgets/common/app_states.dart';
import '../../widgets/common/skeletons.dart';

/// Descargas para lectura sin conexión.
///
/// Cada obra tiene su propio estado (pendiente, descargando, en pausa,
/// fallida, completa) y sólo se ofrecen acciones que tienen sentido para él:
/// reintentar lo que falló, reanudar lo pausado y borrar lo terminado.
class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadsAsync = ref.watch(downloadsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          Consumer(
            builder: (context, ref, _) {
              final downloads = ref.watch(downloadsProvider).valueOrNull;
              final hasCompleted =
                  downloads
                      ?.where((d) => d.status == DownloadStatusEntity.completed)
                      .isNotEmpty ??
                  false;
              return IconButton(
                tooltip: 'Clear completed',
                icon: const Icon(Icons.cleaning_services_outlined),
                onPressed: hasCompleted
                    ? () => _clearCompleted(context, ref)
                    : null,
              );
            },
          ),
          const SizedBox(width: UiConstants.spaceXs),
        ],
      ),
      body: downloadsAsync.when(
        loading: () => const RowListSkeleton(),
        error: (error, _) => AppErrorView(
          error: error,
          onRetry: () => ref.invalidate(downloadsProvider),
        ),
        data: (downloads) {
          if (downloads.isEmpty) {
            return const AppEmptyView(
              icon: Icons.download_outlined,
              title: 'No downloads yet',
              message:
                  'Download a work from its detail page to read it without a connection.',
            );
          }

          final pending = downloads
              .where((d) => d.status != DownloadStatusEntity.completed)
              .toList();
          final completed = downloads
              .where((d) => d.status == DownloadStatusEntity.completed)
              .toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(downloadsProvider),
            child: ListView(
              padding: const EdgeInsets.all(UiConstants.pagePadding),
              children: [
                if (pending.isNotEmpty) ...[
                  Text(
                    'In progress',
                    style: context.theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: UiConstants.spaceSm),
                  for (final download in pending) ...[
                    _DownloadTile(download: download),
                    const SizedBox(height: UiConstants.spaceSm),
                  ],
                  const SizedBox(height: UiConstants.spaceLg),
                ],
                if (completed.isNotEmpty) ...[
                  Text(
                    'Available offline',
                    style: context.theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: UiConstants.spaceSm),
                  for (final download in completed) ...[
                    _DownloadTile(download: download),
                    const SizedBox(height: UiConstants.spaceSm),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _clearCompleted(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Remove completed downloads?',
      message:
          'Chapters that are already downloaded will be deleted from this device. '
          'You can download them again whenever you want.',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;

    final result = await ref.read(downloadRepositoryProvider).clearCompleted();
    if (!context.mounted) return;

    if (result is! Success<void>) {
      context.showSnackBar('Could not clear downloads', isError: true);
      return;
    }
    ref.invalidate(downloadsProvider);
    context.showSnackBar('Completed downloads removed');
  }
}

/// Fila de una descarga, con el estado y la acción que le corresponde.
class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.download});

  final DownloadEntity download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final status = download.status;

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // Sólo las descargas terminadas llevan a la obra: durante la descarga
        // la ficha todavía no tiene sentido.
        onTap: status == DownloadStatusEntity.completed
            ? () async {
                if (download.filePath != null) {
                  final opened = await OpenFile.open(download.filePath!);
                  if (context.mounted && opened.type != ResultType.done) {
                    context.showSnackBar(opened.message);
                  }
                  return;
                }
                final progress = await ref.read(
                  readingProgressProvider(download.workId).future,
                );
                if (context.mounted) {
                  context.push(
                    '/reader/${download.workId}/${(progress?.chapterNumber ?? 1).clamp(1, download.totalChapters)}?edition=${download.targetLanguage ?? 'original'}',
                  );
                }
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(UiConstants.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (status == DownloadStatusEntity.completed)
                    BookArt(
                      id: download.workId,
                      title: download.workTitle,
                      size: const Size(54, 76),
                    )
                  else
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _statusColor(
                          context,
                          status,
                        ).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(
                          UiConstants.smallBorderRadius,
                        ),
                      ),
                      child: Icon(
                        _statusIcon(status),
                        size: 20,
                        color: _statusColor(context, status),
                      ),
                    ),
                  const SizedBox(width: UiConstants.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          download.workTitle ?? 'Work ${download.workId}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          download.targetLanguage == null
                              ? 'Original'
                              : 'Translated · ${TranslationConstants.shortLabelOf(download.targetLanguage!)}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          _subtitle(download),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _ActionMenu(download: download),
                ],
              ),
              if (status == DownloadStatusEntity.downloading ||
                  status == DownloadStatusEntity.pending) ...[
                const SizedBox(height: UiConstants.spaceMd),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: download.progress <= 0
                      ? const LinearProgressIndicator(minHeight: 5)
                      : TweenAnimationBuilder<double>(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOut,
                          tween: Tween(end: download.progress.clamp(0.0, 1.0)),
                          builder: (_, value, _) => LinearProgressIndicator(
                            value: value,
                            minHeight: 5,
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

  String _subtitle(DownloadEntity download) {
    final status = download.status;
    return switch (status) {
      DownloadStatusEntity.completed =>
        '${download.downloadedChapters} chapters · added ${TextUtils.timeAgo(download.createdAt)}',
      DownloadStatusEntity.failed when download.failureReason != null =>
        '${download.downloadedChapters}/${download.totalChapters} chapters saved · ${download.failureReason}',
      DownloadStatusEntity.failed =>
        download.targetLanguage == null
            ? 'Check Wi-Fi and retry. Saved chapters will be reused.'
            : 'Check Wi-Fi, translation settings and provider limits, then retry.',
      DownloadStatusEntity.paused =>
        'Paused at chapter ${download.downloadedChapters} of ${download.totalChapters}',
      DownloadStatusEntity.downloading =>
        'Downloading ${download.downloadedChapters} of ${download.totalChapters}',
      DownloadStatusEntity.pending => 'Waiting to start',
    };
  }
}

/// Menú contextual con la acción válida para cada estado.
class _ActionMenu extends ConsumerWidget {
  const _ActionMenu({required this.download});

  final DownloadEntity download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(downloadRepositoryProvider);

    final actions = <({IconData icon, String label, VoidCallback onPressed})>[
      if (download.status == DownloadStatusEntity.failed)
        (
          icon: Icons.refresh_rounded,
          label: 'Retry',
          onPressed: () => _run(
            context,
            ref,
            () => repository.resumeDownload(download.id),
            'Retrying download',
          ),
        ),
      if (download.status == DownloadStatusEntity.paused)
        (
          icon: Icons.play_arrow_rounded,
          label: 'Resume',
          onPressed: () => _run(
            context,
            ref,
            () => repository.resumeDownload(download.id),
            'Download resumed',
          ),
        ),
      if (download.status == DownloadStatusEntity.downloading)
        (
          icon: Icons.pause_rounded,
          label: 'Pause',
          onPressed: () => _run(
            context,
            ref,
            () => repository.pauseDownload(download.id),
            'Download paused',
          ),
        ),
      if (download.status != DownloadStatusEntity.completed)
        (
          icon: Icons.cancel_rounded,
          label: 'Cancel',
          onPressed: () => _run(
            context,
            ref,
            () => repository.cancelDownload(download.id),
            'Download cancelled',
          ),
        ),
      (
        icon: Icons.delete_outline_rounded,
        label: 'Delete',
        onPressed: () => _run(
          context,
          ref,
          () => repository.deleteDownload(download.id),
          'Download deleted',
        ),
      ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    return PopupMenuButton<int>(
      tooltip: 'Download options',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (index) => actions[index].onPressed(),
      itemBuilder: (context) => [
        for (final action in actions)
          PopupMenuItem<int>(
            value: actions.indexOf(action),
            child: Row(
              children: [
                Icon(action.icon, size: 18),
                const SizedBox(width: UiConstants.spaceMd),
                Text(action.label),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<Result<void>> Function() action,
    String successMessage,
  ) async {
    final result = await action();
    if (!context.mounted) return;

    if (result is! Success<void>) {
      context.showSnackBar('Check the download for details.', isError: true);
      return;
    }
    ref.invalidate(downloadsProvider);
    context.showSnackBar(successMessage);
  }
}

/// Aspecto de cada estado de descarga, con los colores de la paleta.
IconData _statusIcon(DownloadStatusEntity status) => switch (status) {
  DownloadStatusEntity.pending => Icons.hourglass_empty_rounded,
  DownloadStatusEntity.downloading => Icons.downloading_rounded,
  DownloadStatusEntity.completed => Icons.offline_pin_outlined,
  DownloadStatusEntity.failed => Icons.error_outline_rounded,
  DownloadStatusEntity.paused => Icons.pause_rounded,
};

Color _statusColor(BuildContext context, DownloadStatusEntity status) =>
    switch (status) {
      DownloadStatusEntity.pending => context.palette.warning,
      DownloadStatusEntity.downloading => context.palette.info,
      DownloadStatusEntity.completed => context.palette.success,
      DownloadStatusEntity.failed => AppColors.error,
      DownloadStatusEntity.paused => AppColors.paused,
    };
