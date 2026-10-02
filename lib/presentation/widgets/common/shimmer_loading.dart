import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Bloque de carga con brillo, con los colores tomados del tema.
///
/// Es la base de todos los esqueletos: nunca se usa un `CircularProgressIndicator`
/// donde se espera contenido (listas, tarjetas, paneles).
class ShimmerLoading extends StatelessWidget {
  const ShimmerLoading({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 12,
    this.color,
  });

  final double width;
  final double height;
  final double borderRadius;

  /// Color del bloque. Por defecto, la superficie elevada del tema; el lector
  /// le pasa el color de su propio papel para no delatar el cambio de fondo.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final base = color ?? theme.colorScheme.surfaceContainerHigh;
    final highlight = color != null
        ? Color.lerp(base, isDark ? Colors.white : Colors.black, 0.06)!
        : (isDark
              ? theme.colorScheme.surfaceContainerHighest
              : theme.colorScheme.surfaceContainerLowest);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      period: const Duration(milliseconds: 1400),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

/// Grupo de esqueletos con el mismo alto y separaciones verticales.
///
/// Reduce el ruido en el código de las pantallas frente a repetir [Padding] +
/// [ShimmerLoading] a mano.
class ShimmerLines extends StatelessWidget {
  const ShimmerLines({
    super.key,
    required this.count,
    required this.height,
    this.width = double.infinity,
    this.spacing = 8,
    this.borderRadius = 6,
    this.lastWidthFactor = 0.6,
    this.color,
  });

  final int count;
  final double height;
  final double width;
  final double spacing;
  final double borderRadius;
  final Color? color;

  /// El último bloque se acorta: imita un párrafo de texto real.
  final double lastWidthFactor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List<Widget>.generate(count, (index) {
        final isLast = index == count - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : spacing),
          child: ShimmerLoading(
            height: height,
            borderRadius: borderRadius,
            color: color,
            width: isLast && count > 1 ? width * lastWidthFactor : width,
          ),
        );
      }),
    );
  }
}
