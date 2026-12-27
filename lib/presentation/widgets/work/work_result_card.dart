import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/work_entity.dart';
import '../common/stat_pill.dart';
import 'tag_chip.dart';
import 'work_badges.dart';
import 'work_cover.dart';

/// Tarjeta de resultado de búsqueda.
///
/// Es la unidad de escaneo de la app: portada, título, autor, resumen de dos
/// líneas, distintivos, línea de metadatos y los tags de fandom. Todo lo que
/// exceda el presupuesto de información se omite para que un resultado ocupe
/// como mucho unos 150px de alto.
///
/// Tolera datos parciales: si la obra viene de la biblioteca local (sólo
/// título y autor) muestra únicamente lo que existe.
class WorkResultCard extends StatelessWidget {
  const WorkResultCard({
    super.key,
    required this.work,
    this.onTap,
    this.trailing,
    this.showSummary = true,
    this.summaryLines = 2,
    this.maxFandoms = 2,
  });

  final WorkEntity work;
  final VoidCallback? onTap;

  /// Acción secundaria (favorito, menú).
  final Widget? trailing;

  final bool showSummary;
  final int summaryLines;
  final int maxFandoms;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = TextUtils.stripHtml(work.summary ?? '').trim();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(UiConstants.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WorkCover(work: work),
                  const SizedBox(width: UiConstants.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          work.title ?? 'Untitled',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 19,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (work.authors.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            work.authors.join(', '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: UiConstants.spaceSm),
                        WorkBadgeRow(work: work),
                        const SizedBox(height: UiConstants.spaceSm),
                        WorkMetaLine(work: work),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: UiConstants.spaceXs),
                    trailing!,
                  ],
                ],
              ),
              if (showSummary && summary.isNotEmpty) ...[
                const SizedBox(height: UiConstants.spaceMd),
                Text(
                  summary,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                  maxLines: summaryLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (work.fandoms.isNotEmpty) ...[
                const SizedBox(height: UiConstants.spaceMd),
                _FandomTags(fandoms: work.fandoms, maxVisible: maxFandoms),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiquetas de fandom con overflow controlado: como mucho [maxVisible] y un
/// contador con el resto, en lugar de una fila horizontal que corta el texto.
class _FandomTags extends StatelessWidget {
  const _FandomTags({required this.fandoms, required this.maxVisible});

  final List<String> fandoms;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = fandoms.take(maxVisible);
    final hidden = fandoms.length - visible.length;

    return Wrap(
      spacing: UiConstants.spaceSm,
      runSpacing: UiConstants.spaceXs,
      children: [
        for (final fandom in visible)
          TagChip(label: fandom, icon: Icons.category_outlined, dense: true),
        if (hidden > 0)
          Text(
            '+$hidden',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Fila compacta para listas donde la obra no trae más que título y autor
/// (biblioteca local, historial, descargas).
///
/// Acepta texto libre a propósito: esas pantallas guardan entidades distintas
/// y todas comparten esta forma.
class WorkSummaryTile extends StatelessWidget {
  const WorkSummaryTile({
    super.key,
    required this.title,
    this.subtitle,
    this.meta,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  final String? title;
  final String? subtitle;

  /// Línea de metadatos opcional (estado, progreso, fecha).
  final Widget? meta;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: UiConstants.cardPadding,
            vertical: UiConstants.spaceMd,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: UiConstants.spaceMd),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title ?? 'Unknown work',
                      style: theme.textTheme.titleSmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (meta != null) ...[
                      const SizedBox(height: UiConstants.spaceXs),
                      meta!,
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: UiConstants.spaceSm),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de la ficha de obra con las métricas completas.
class WorkStatsGrid extends StatelessWidget {
  const WorkStatsGrid({super.key, required this.work});

  final WorkEntity work;

  @override
  Widget build(BuildContext context) {
    final stats = <({IconData icon, String value, String label})>[
      (
        icon: Icons.list_alt_outlined,
        value: work.expectedChapters != null && work.expectedChapters! > 0
            ? '${work.nchapters}/${work.expectedChapters}'
            : '${work.nchapters}',
        label: 'Chapters',
      ),
      (
        icon: Icons.menu_book_outlined,
        value: TextUtils.formatWordCount(work.words),
        label: 'Words',
      ),
      (
        icon: Icons.favorite_border_rounded,
        value: TextUtils.formatNumber(work.kudos),
        label: 'Kudos',
      ),
      (
        icon: Icons.visibility_outlined,
        value: TextUtils.formatNumber(work.hits),
        label: 'Hits',
      ),
      (
        icon: Icons.mode_comment_outlined,
        value: TextUtils.formatNumber(work.comments),
        label: 'Comments',
      ),
      (
        icon: Icons.bookmark_border_rounded,
        value: TextUtils.formatNumber(work.bookmarks),
        label: 'Bookmarks',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // 3 columnas en móvil, 6 en anchas: nunca se desborda, sea cual sea el
        // tamaño de fuente del sistema.
        final columns = constraints.maxWidth >= 560 ? 6 : 3;
        return Wrap(
          spacing: UiConstants.spaceXs,
          runSpacing: UiConstants.spaceLg,
          alignment: WrapAlignment.spaceBetween,
          children: [
            for (final stat in stats)
              SizedBox(
                width:
                    (constraints.maxWidth -
                        UiConstants.spaceXs * (columns - 1)) /
                    columns,
                child: StatBlock(
                  icon: stat.icon,
                  value: stat.value,
                  label: stat.label,
                ),
              ),
          ],
        );
      },
    );
  }
}
