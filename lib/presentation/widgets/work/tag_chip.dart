import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';

/// Etiqueta compacta de metadato (fandom, relación, tag, idioma…).
///
/// Táctil cuando [onTap] se informa: los tags de una ficha de obra son la vía
/// más corta para buscar algo relacionado, así que se comportan como botones.
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.onTap,
    this.onRemove,
    this.dense = false,
  });

  final String label;

  /// Tinte de la etiqueta. Por defecto, el color neutro del tema.
  final Color? color;
  final IconData? icon;

  /// Convierte la etiqueta en un objetivo táctil de 48px de alto.
  final VoidCallback? onTap;

  /// Añade una "x" para quitar el filtro.
  final VoidCallback? onRemove;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = color ?? scheme.onSurfaceVariant;
    final isInteractive = onTap != null || onRemove != null;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: dense ? 13 : 15, color: tint),
          const SizedBox(width: UiConstants.spaceXs + 1),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: dense ? 1 : 3,
            overflow: TextOverflow.ellipsis,
            style:
                (dense
                        ? theme.textTheme.labelSmall
                        : theme.textTheme.labelMedium)
                    ?.copyWith(color: tint),
          ),
        ),
        if (onRemove != null) ...[
          const SizedBox(width: UiConstants.spaceXs),
          Icon(Icons.close_rounded, size: dense ? 13 : 15, color: tint),
        ],
      ],
    );

    return Semantics(
      button: isInteractive,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(UiConstants.chipBorderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap ?? onRemove,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: dense ? 8 : 10,
              vertical: isInteractive
                  ? 10
                  : dense
                  ? 4
                  : 6,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
