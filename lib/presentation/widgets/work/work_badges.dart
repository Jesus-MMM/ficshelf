import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/text_utils.dart';
import '../../../domain/entities/work_entity.dart';

/// Distintivo de clasificación de AO3 ("General", "Teen", "Mature",
/// "Explicit"). El color sale de la paleta del tema para mantener contraste en
/// modo claro y oscuro.
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating, this.dense = false});

  final String? rating;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.ratingColor(rating);
    final label = workRatingLabel(rating);
    return _Badge(
      label: label,
      color: color,
      icon: Icons.shield_outlined,
      dense: dense,
    );
  }
}

/// Distintivo de estado de la obra: completada o en curso.
class CompletionBadge extends StatelessWidget {
  const CompletionBadge({
    super.key,
    required this.complete,
    this.dense = false,
  });

  final bool complete;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = complete ? palette.success : palette.warning;
    return _Badge(
      label: complete ? 'Completed' : 'In progress',
      color: color,
      icon: complete
          ? Icons.check_circle_outline_rounded
          : Icons.timelapse_rounded,
      dense: dense,
    );
  }
}

/// Distintivo genérico de una sola palabra.
class MetaBadge extends StatelessWidget {
  const MetaBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) =>
      _Badge(label: label, color: color, icon: icon, dense: dense);
}

/// Fila de distintivos de una obra: rating, estado e idioma.
///
/// Sólo muestra lo que la obra realmente declara: si no hay rating, no inventa
/// una etiqueta.
class WorkBadgeRow extends StatelessWidget {
  const WorkBadgeRow({
    super.key,
    required this.work,
    this.dense = true,
    this.showRating = true,
    this.showCompletion = true,
    this.showLanguage = false,
  });

  final WorkEntity work;
  final bool dense;
  final bool showRating;
  final bool showCompletion;
  final bool showLanguage;

  @override
  Widget build(BuildContext context) {
    final badges = <Widget>[];

    if (showRating && work.rating != null && work.rating!.isNotEmpty) {
      badges.add(RatingBadge(rating: work.rating, dense: dense));
    }
    if (showCompletion) {
      badges.add(CompletionBadge(complete: work.complete, dense: dense));
    }
    if (showLanguage && work.language != null && work.language!.isNotEmpty) {
      badges.add(
        MetaBadge(
          label: work.language!,
          color: context.palette.info,
          icon: Icons.translate_rounded,
          dense: dense,
        ),
      );
    }

    if (badges.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: UiConstants.spaceSm,
      runSpacing: UiConstants.spaceXs,
      children: badges,
    );
  }
}

/// Estado de la obra resumido en una línea ("12.3k words · 4 ch · 1.2k kudos").
///
/// Usa los datos disponibles y omite los que no lo están, en vez de mostrar
/// ceros que se tomarían como datos reales.
class WorkMetaLine extends StatelessWidget {
  const WorkMetaLine({super.key, required this.work, this.showHits = false});

  final WorkEntity work;
  final bool showHits;

  @override
  Widget build(BuildContext context) {
    final parts = <({IconData icon, String value, String label})>[];

    if (work.words > 0) {
      parts.add((
        icon: Icons.menu_book_outlined,
        value: TextUtils.formatWordCount(work.words),
        label: 'words',
      ));
    }
    if (work.nchapters > 0) {
      parts.add((
        icon: Icons.list_alt_outlined,
        value: '${work.nchapters}',
        label: 'chapters',
      ));
    }
    if (work.kudos > 0) {
      parts.add((
        icon: Icons.favorite_border_rounded,
        value: TextUtils.formatNumber(work.kudos),
        label: 'kudos',
      ));
    }
    if (showHits && work.hits > 0) {
      parts.add((
        icon: Icons.visibility_outlined,
        value: TextUtils.formatNumber(work.hits),
        label: 'hits',
      ));
    }

    if (parts.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Wrap(
      spacing: UiConstants.spaceMd,
      runSpacing: UiConstants.spaceXs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final part in parts)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                part.icon,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                part.value,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (part != parts.last)
                Text(
                  ' · ',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(UiConstants.chipBorderRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style:
                  (dense
                          ? theme.textTheme.labelSmall
                          : theme.textTheme.labelMedium)
                      ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
