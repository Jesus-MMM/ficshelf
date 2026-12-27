import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Reloj compartido de todos los esqueletos.
///
/// Antes cada [ShimmerLoading] creaba su propio `AnimationController` a 60 fps:
/// una lista de 5 tarjetas con 6 bloques montaba ~30 tickers simultáneos. Aquí
/// un único controlador (que además se detiene cuando no hay esqueletos en
/// pantalla) alimenta todos los bloques.
class ShimmerClock {
  ShimmerClock(TickerProvider vsync)
    : _controller = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 1400),
      );

  final AnimationController _controller;
  Animation<double> get progress => _controller.view;
  int _users = 0;

  void acquire() {
    _users++;
    if (_users == 1) _controller.repeat();
  }

  void release() {
    if (_users <= 0) return;
    _users--;
    if (_users == 0) _controller.stop();
  }

  void dispose() {
    _controller.dispose();
  }
}

class SharedShimmerClock extends InheritedWidget {
  const SharedShimmerClock({
    super.key,
    required this.clock,
    required super.child,
  });

  final ShimmerClock clock;

  static ShimmerClock? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SharedShimmerClock>()?.clock;

  @override
  bool updateShouldNotify(SharedShimmerClock oldWidget) =>
      oldWidget.clock != clock;
}

/// Bloque de carga con brillo, con los colores tomados del tema.
///
/// Es la base de todos los esqueletos: nunca se usa un `CircularProgressIndicator`
/// donde se espera contenido (listas, tarjetas, paneles).
class ShimmerLoading extends StatefulWidget {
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
  State<ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<ShimmerLoading> {
  ShimmerClock? _clock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clock =
        TickerMode.of(context) && !MediaQuery.disableAnimationsOf(context)
        ? SharedShimmerClock.maybeOf(context)
        : null;
    if (clock == _clock) return;
    _clock?.release();
    _clock = clock;
    _clock?.acquire();
  }

  @override
  void dispose() {
    _clock?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final base = widget.color ?? theme.colorScheme.surfaceContainerHigh;
    final highlight = widget.color != null
        ? Color.lerp(base, isDark ? Colors.white : Colors.black, 0.06)!
        : (isDark
              ? theme.colorScheme.surfaceContainerHighest
              : theme.colorScheme.surfaceContainerLowest);

    final clock = _clock;
    final radius = BorderRadius.circular(widget.borderRadius);
    if (clock == null) {
      final block = Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: base, borderRadius: radius),
      );
      if (!TickerMode.of(context) || MediaQuery.disableAnimationsOf(context)) {
        return block;
      }
      return Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: block,
      );
    }
    return CustomPaint(
      size: Size(widget.width, widget.height),
      painter: _BlockPainter(clock.progress, radius, base, highlight),
    );
  }
}

// El reloj sólo invalida la pintura; no hay un ShaderMask ni un build por bloque.
class _BlockPainter extends CustomPainter {
  _BlockPainter(this.progress, this.radius, Color base, Color highlight)
    : gradient = LinearGradient(
        colors: [base, highlight, base],
        stops: const [0.35, 0.5, 0.65],
      ),
      super(repaint: progress);
  final Animation<double> progress;
  final BorderRadius radius;
  final LinearGradient gradient;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Rect.fromLTWH(
      (progress.value - 1) * 2 * size.width,
      0,
      3 * size.width,
      size.height,
    );
    canvas.drawRRect(
      radius.toRRect(Offset.zero & size),
      Paint()..shader = gradient.createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.progress != progress ||
      old.gradient != gradient ||
      old.radius != radius;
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
