import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/theme/app_palette.dart';
import 'shimmer_loading.dart';

/// Esqueletos de las listas de obras.
///
/// Un loading spiegelado a la tarjeta real: mismo ritmo, misma altura, misma
/// jerarquía. Reduce el salto de layout al cargar y comunica la forma del
/// contenido antes de que exista.
class WorkListSkeleton extends StatelessWidget {
  const WorkListSkeleton({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(UiConstants.pagePadding),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: UiConstants.spaceMd),
      itemBuilder: (_, _) => const WorkCardSkeleton(),
    );
  }
}

/// Esqueleto de una tarjeta de resultado.
class WorkCardSkeleton extends StatelessWidget {
  const WorkCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(UiConstants.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerLoading(height: 18, width: 220, borderRadius: 6),
          const SizedBox(height: UiConstants.spaceSm),
          const ShimmerLoading(height: 13, width: 140, borderRadius: 6),
          const SizedBox(height: UiConstants.spaceLg),
          const ShimmerLines(count: 3, height: 11),
          const SizedBox(height: UiConstants.spaceLg),
          const ShimmerLoading(height: 22, width: 180, borderRadius: 11),
        ],
      ),
    );
  }
}

/// Esqueleto del carrusel horizontal de Inicio.
class WorkRailSkeleton extends StatelessWidget {
  const WorkRailSkeleton({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: RailMetrics.cardHeight(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: UiConstants.pagePadding,
        ),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: UiConstants.spaceMd),
        itemBuilder: (_, _) => ShimmerLoading(
          width: UiConstants.railCardWidth,
          height: RailMetrics.cardHeight(context),
          borderRadius: UiConstants.cardBorderRadius,
        ),
      ),
    );
  }
}

/// Dimensiones de las tarjetas del carrusel, compartidas por el esqueleto y la
/// tarjeta real para que no haya salto al cargar.
class RailMetrics {
  RailMetrics._();

  static const double coverHeight = 92;
  static double cardHeight(BuildContext context) =>
      coverHeight + 44 + MediaQuery.textScalerOf(context).scale(86);
}

/// Esqueleto de una rejilla de estanterías (Biblioteca).
class ShelfGridSkeleton extends StatelessWidget {
  const ShelfGridSkeleton({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(UiConstants.pagePadding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: UiConstants.spaceMd,
            crossAxisSpacing: UiConstants.spaceMd,
            childAspectRatio: 1.45,
          ),
          itemCount: count,
          itemBuilder: (_, _) => DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(UiConstants.cardBorderRadius),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: const Padding(
              padding: EdgeInsets.all(UiConstants.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerLoading(height: 40, width: 40, borderRadius: 12),
                  ShimmerLines(count: 2, height: 12, spacing: 6),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Esqueleto de una lista de filas simples (historial, descargas).
class RowListSkeleton extends StatelessWidget {
  const RowListSkeleton({super.key, this.count = 6, this.hasSubtitle = true});

  final int count;
  final bool hasSubtitle;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(UiConstants.pagePadding),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: UiConstants.spaceSm),
      itemBuilder: (_, _) => Padding(
        padding: const EdgeInsets.all(UiConstants.spaceMd),
        child: Row(
          children: [
            const ShimmerLoading(height: 44, width: 44, borderRadius: 12),
            const SizedBox(width: UiConstants.spaceMd),
            Expanded(
              child: ShimmerLines(
                count: hasSubtitle ? 2 : 1,
                height: 12,
                lastWidthFactor: 0.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Esqueleto del cuerpo del lector.
class ReaderSkeleton extends StatelessWidget {
  const ReaderSkeleton({super.key, this.paper});

  /// Se usa el mismo papel que el lector para que la transición sea invisible.
  final ReaderPaper? paper;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = paper?.background ?? scheme.surface;
    final blockColor = paper?.outline ?? scheme.surfaceContainerHigh;

    return ColoredBox(
      color: background,
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: UiConstants.spaceXl,
          vertical: UiConstants.spaceXl,
        ),
        children: [
          ShimmerLoading(
            height: 24,
            width: 180,
            borderRadius: 6,
            // El esqueleto del lector debe verse sobre su propio papel, no
            // sobre la superficie de la app.
            color: blockColor,
          ),
          const SizedBox(height: UiConstants.spaceXl),
          for (var i = 0; i < 8; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: UiConstants.spaceMd),
              child: ShimmerLoading(
                height: 13,
                borderRadius: 6,
                color: blockColor,
                width: i.isEven ? double.infinity : 180,
              ),
            ),
        ],
      ),
    );
  }
}
