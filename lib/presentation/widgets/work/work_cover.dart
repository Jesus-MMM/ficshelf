import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/theme/typography.dart';
import '../../../domain/entities/work_entity.dart';

/// Portada mínima y determinista de una obra.
///
/// AO3 no tiene portadas reales, así que en lugar de inventar imágenes o
/// degradados de colores se usa la inicial del título sobre la superficie del
/// tema: da un ancla visual reconocible en las listas, sin datos ficticios ni
/// imágenes rotas que cargar.
class WorkCover extends StatelessWidget {
  const WorkCover({
    super.key,
    required this.work,
    this.size = const Size(56, 76),
    this.radius = UiConstants.smallBorderRadius,
  });

  final WorkEntity work;
  final Size size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = _initialOf(work.title);
    final fandom = work.fandoms.isNotEmpty ? work.fandoms.first : null;

    return Semantics(
      label: fandom == null ? 'Cover' : '$fandom cover',
      image: true,
      excludeSemantics: true,
      child: Container(
        width: size.width,
        height: size.height,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Franja de acento: diferencia obras sin añadir color.
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                height: 3,
                color: theme.colorScheme.primary.withValues(alpha: 0.55),
              ),
            ),
            Center(
              child: Text(
                initial,
                style: AppTypography.display(
                  fontSize: size.height * 0.42,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary.withValues(alpha: 0.75),
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _initialOf(String? title) {
    final trimmed = title?.trim();
    if (trimmed == null || trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}

/// Icono de "no hay portada" para sitios donde sólo hace falta un marcador.
class WorkGlyph extends StatelessWidget {
  const WorkGlyph({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
      ),
      child: Icon(
        Icons.auto_stories_outlined,
        size: size * 0.5,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}
