import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import 'work_cover.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/work_entity.dart';
import '../common/skeletons.dart';

/// Tarjeta de los carruseles horizontales de Inicio.
///
/// Anchura fija, portada con la inicial, título de dos líneas y una línea de
/// progreso cuando la obra se está leyendo.
class WorkRailCard extends StatelessWidget {
  const WorkRailCard({
    super.key,
    required this.work,
    this.onTap,
    this.progress,
    this.trailingLabel,
  });

  final WorkEntity work;
  final VoidCallback? onTap;

  /// Progreso de lectura 0..1. Si es `null`, no se muestra barra.
  final double? progress;

  /// Etiqueta corta sobre la portada (p. ej. "Ch. 4").
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: UiConstants.railCardWidth,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(UiConstants.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: RailMetrics.coverHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BookArt(
                        id: work.id,
                        title: work.title,
                        size: const Size(132, RailMetrics.coverHeight),
                      ),
                      if (trailingLabel != null)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(
                                UiConstants.chipBorderRadius,
                              ),
                            ),
                            child: Text(
                              trailingLabel!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: UiConstants.spaceSm),
                Text(
                  work.title ?? 'Untitled',
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      work.fandoms.isNotEmpty
                          ? work.fandoms.first
                          : (work.authors.isNotEmpty ? work.authors.first : ''),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (progress != null) ...[
                  const SizedBox(height: UiConstants.spaceXs),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress!.clamp(0.0, 1.0),
                            minHeight: 4,
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: UiConstants.spaceSm),
                      Text(
                        '${(progress! * 100).round()}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: UiConstants.spaceXs),
                  Text(
                    '${work.nchapters} ${work.nchapters == 1 ? 'chapter' : 'chapters'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de "continuar leyendo": obra + capítulo actual + cuándo se leyó.
///
/// Usa [ReadingHistoryEntity] porque el historial local sólo guarda título,
/// obra y capítulo: no inventa portada ni datos que no estén guardados.
class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({
    super.key,
    required this.workId,
    required this.workTitle,
    required this.chapterNumber,
    required this.lastReadAt,
    this.progress,
    this.onTap,
    this.onRemove,
    this.featured = false,
  });

  final bool featured;
  final int workId;
  final String? workTitle;
  final int chapterNumber;
  final DateTime lastReadAt;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      color: featured ? scheme.primaryContainer : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            featured ? 16 : 10,
            4,
            featured ? 16 : 10,
          ),
          child: Row(
            children: [
              BookArt(
                id: workId,
                title: workTitle,
                size: featured ? const Size(82, 112) : const Size(44, 56),
              ),
              const SizedBox(width: UiConstants.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      workTitle ?? 'Work $workId',
                      style: featured
                          ? theme.textTheme.headlineMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            )
                          : theme.textTheme.titleSmall,
                      maxLines: featured ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Chapter $chapterNumber · ${TextUtils.timeAgo(lastReadAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: featured
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    if (featured) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.menu_book_rounded, size: 18),
                        label: const Text('Resume'),
                      ),
                    ],
                    if (progress != null && progress! > 0) ...[
                      const SizedBox(height: UiConstants.spaceSm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress!.clamp(0.0, 1.0),
                          minHeight: 4,
                          backgroundColor: scheme.surfaceContainerHighest,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: 'Remove from history',
                  onPressed: onRemove,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
