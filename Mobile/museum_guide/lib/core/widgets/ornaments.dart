import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// A gold hairline with a small lotus-bud diamond at its centre — the guide's
/// section divider, inspired by temple frieze bands.
class LotusDivider extends StatelessWidget {
  const LotusDivider({super.key, this.width = 120, this.color});

  final double width;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: 14,
        child: CustomPaint(painter: _LotusDividerPainter(color ?? context.palette.gold)),
      ),
    );
  }
}

class _LotusDividerPainter extends CustomPainter {
  _LotusDividerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final cx = size.width / 2;
    final line = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, cy), Offset(cx - 12, cy), line);
    canvas.drawLine(Offset(cx + 12, cy), Offset(size.width, cy), line);
    final fill = Paint()..color = color;
    final petal = Path()
      ..moveTo(cx, cy - 6)
      ..quadraticBezierTo(cx + 5, cy, cx, cy + 6)
      ..quadraticBezierTo(cx - 5, cy, cx, cy - 6);
    canvas.drawPath(petal, fill);
    canvas.drawCircle(Offset(cx - 9, cy), 1.6, fill);
    canvas.drawCircle(Offset(cx + 9, cy), 1.6, fill);
  }

  @override
  bool shouldRepaint(covariant _LotusDividerPainter old) => old.color != color;
}

/// Subtle repeating frieze of stepped triangles (a nod to cavetto cornices and
/// pyramid profiles). Used as a texture on dark hero surfaces.
class FriezePattern extends StatelessWidget {
  const FriezePattern({super.key, this.opacity = 0.08, this.color});

  final double opacity;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          painter: _FriezePainter((color ?? MuseumColors.goldBright).withValues(alpha: opacity)),
          size: Size.infinite,
        ),
      );
}

class _FriezePainter extends CustomPainter {
  _FriezePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 28.0;
    for (var y = 0.0; y < size.height + step; y += step) {
      final offset = ((y / step).floor().isEven) ? 0.0 : step / 2;
      for (var x = -step; x < size.width + step; x += step) {
        final path = Path()
          ..moveTo(x + offset, y + step * 0.8)
          ..lineTo(x + offset + step / 2, y + step * 0.2)
          ..lineTo(x + offset + step, y + step * 0.8);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FriezePainter old) => old.color != color;
}

/// Winged-sun-inspired emblem for the brand mark (abstract, not a reproduction).
class MuseumEmblem extends StatelessWidget {
  const MuseumEmblem({super.key, this.size = 72, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _EmblemPainter(color ?? context.palette.gold)),
        ),
      );
}

class _EmblemPainter extends CustomPainter {
  _EmblemPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.16;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.03
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    canvas.drawCircle(c, r, fill);
    canvas.drawCircle(c, size.width * 0.46, stroke..color = color.withValues(alpha: 0.35));
    stroke.color = color;
    // Wings: three feathered arcs on each side.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 3; i++) {
        final len = size.width * (0.32 - i * 0.07);
        final y = c.dy + i * size.height * 0.06;
        final start = Offset(c.dx + side * (r + size.width * 0.04), y);
        final end = Offset(start.dx + side * len, y - size.height * (0.1 - i * 0.03));
        final ctrl = Offset((start.dx + end.dx) / 2, y + size.height * 0.04);
        canvas.drawPath(Path()..moveTo(start.dx, start.dy)..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy), stroke);
      }
    }
    // Pyramid base.
    final base = Path()
      ..moveTo(c.dx - size.width * 0.18, c.dy + size.height * 0.36)
      ..lineTo(c.dx, c.dy + size.height * 0.2)
      ..lineTo(c.dx + size.width * 0.18, c.dy + size.height * 0.36);
    canvas.drawPath(base, stroke);
  }

  @override
  bool shouldRepaint(covariant _EmblemPainter old) => old.color != color;
}
