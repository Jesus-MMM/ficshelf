import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';

/// Limita el ancho del contenido en pantallas anchas.
///
/// En vertical la app ocupa todo el ancho (móvil); en horizontal, tablets o
/// plegables, las listas y tarjetas se centran para no quedar en líneas de
/// 900px. No añade scroll: es un simple `Center` + `ConstrainedBox`, así que
/// las listas siguen construyéndose perezosas.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = UiConstants.maxContentWidth,
    this.alignment = Alignment.topCenter,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Columna adaptativa: 1 columna en móvil, [columns] en pantallas anchas.
class ResponsiveColumns extends StatelessWidget {
  const ResponsiveColumns({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = UiConstants.spaceMd,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveColumns = constraints.maxWidth >= 720
            ? columns + 1
            : columns;
        final itemWidth =
            (constraints.maxWidth - spacing * (effectiveColumns - 1)) /
            effectiveColumns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
