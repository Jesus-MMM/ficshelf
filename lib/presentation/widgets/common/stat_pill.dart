import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';

/// Métrica compacta: icono + valor.
///
/// Se usa en tarjetas de resultados, fichas de obra e historial, con
/// [semanticsLabel] para que el valor se anuncie como texto y no sólo como
/// icono + número.
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.dense = false,
    this.color,
  });

  final IconData icon;
  final String value;

  /// Nombre del dato, para lectores de pantalla.
  final String label;

  /// Variante compacta para las líneas de metadatos de las tarjetas.
  final bool dense;

  /// Color del icono; por defecto, el secundario del tema.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = color ?? theme.colorScheme.onSurfaceVariant;
    final textStyle = dense
        ? theme.textTheme.bodySmall
        : theme.textTheme.bodyMedium;

    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: dense ? 14 : 16, color: iconColor),
          const SizedBox(width: UiConstants.spaceXs + 2),
          Text(
            value,
            style: textStyle?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Métrica con etiqueta debajo del valor, para rejillas de estadísticas.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 18,
            color: iconColor ?? theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: UiConstants.spaceXs),
          Text(
            value,
            style: theme.textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
