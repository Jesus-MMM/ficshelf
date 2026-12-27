import 'package:flutter/material.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/theme/typography.dart';
import '../../../domain/entities/work_entity.dart';

/// Una misma obra conserva su ilustración en toda la app.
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
    return Semantics(
      label: 'Cover',
      image: true,
      excludeSemantics: true,
      child: BookArt(
        id: work.id,
        title: work.title,
        size: size,
        radius: radius,
      ),
    );
  }
}

class BookArt extends StatelessWidget {
  const BookArt({
    super.key,
    required this.id,
    required this.title,
    required this.size,
    this.radius = 12,
  });
  final int id;
  final String? title;
  final Size size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final name = title?.trim() ?? '';
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.fromSize(
          size: size,
          child: CustomPaint(
            painter: _Landscape(id),
            child: Center(
              child: Text(
                name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: AppTypography.display(
                  fontSize: size.shortestSide * .48,
                  color: const Color(0xfffff5df),
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paisaje vectorial dibujado localmente, sin imágenes de red ni animación.
class _Landscape extends CustomPainter {
  const _Landscape(this.id);
  final int id;
  static const colors = [
    [0xff472842, 0xffd5766b, 0xffffd4a8],
    [0xff17334b, 0xff499d97, 0xfff9dea7],
    [0xff352452, 0xffa57db8, 0xffffd2ab],
    [0xff542532, 0xffc85064, 0xffffdda1],
    [0xff182747, 0xff638ac4, 0xfff6e3c0],
    [0xff49302f, 0xffd58a54, 0xffffebc1],
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final palette = colors[(id ^ (id >> 5)) % colors.length];
    final night = Color(palette[0]),
        sky = Color(palette[1]),
        gold = Color(palette[2]);
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [night, sky],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
    paint
      ..shader = null
      ..color = gold;
    final w = size.width, h = size.height;
    canvas.drawCircle(
      Offset(w * (id.isEven ? 0.79 : .21), h * .22),
      size.shortestSide * .088,
      paint,
    );
    for (var i = 0; i < 15; i++) {
      final x = ((id + i * 37) % 101) / 101,
          y = ((id ~/ 7 + i * 23) % 61) / 100;
      if (x > .27 && x < .73 && y > .2) continue;
      canvas.drawCircle(
        Offset(w * x, h * y),
        size.shortestSide * (i % 3 == 0 ? 0.011 : .006),
        paint,
      );
    }
    for (var i = 0; i < 3; i++) {
      final y = h * (.62 + i * .09), bend = h * ((id + i).isEven ? 0.28 : -.15);
      final ridge = Path()
        ..moveTo(0, y)
        ..cubicTo(w * .32, y + bend, w * .66, y - bend * .55, w, y + .05 * h)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(
        ridge,
        paint..color = Color.lerp(sky, night, .38 + i * .3)!,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w * .06, h),
      paint..color = const Color(0x22000000),
    );
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.id != id;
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
