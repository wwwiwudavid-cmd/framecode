import 'package:flutter/material.dart';

import '../engine/renderer.dart';
import '../models/frame.dart';
import '../ui/kit.dart';

/// Shows one frame, with an optional ghost of the frame before it, a guide
/// line, a lasso path and a grid.
class FramePainter extends CustomPainter {
  FramePainter({
    required this.frame,
    this.previous,
    this.live,
    this.showOnion = true,
    this.background = Palette.paper,
    this.grid = false,
    this.lasso,
    this.selected = const <int>{},
    this.guide,
    this.preview,
  });

  final Frame frame;
  final Frame? previous;
  final StrokeOp? live;
  final bool showOnion;
  final Color background;
  final bool grid;
  final List<Offset>? lasso;
  final Set<int> selected;
  final (Offset, Offset)? guide;

  /// A shape the ruler tool is drawing right now, not saved yet.
  final DrawOp? preview;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);

    if (showOnion && previous != null && !previous!.isEmpty) {
      paintFrame(canvas, previous!, size, opacity: 0.16);
    }

    paintFrameWithLive(canvas, frame, size, live);

    final DrawOp? shape = preview;
    if (shape != null) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
      shape.paint(canvas, size);
      canvas.restore();
    }

    if (grid) {
      final Paint line = Paint()
        ..color = const Color(0xFF2F7CFF).withValues(alpha: 0.16)
        ..strokeWidth = 1;
      for (int i = 1; i < 8; i++) {
        final double d = size.width / 8 * i;
        canvas.drawLine(Offset(d, 0), Offset(d, size.height), line);
        canvas.drawLine(Offset(0, d), Offset(size.width, d), line);
      }
    }

    final (Offset, Offset)? g = guide;
    if (g != null) {
      final double s = size.width / kCanvasSize;
      final Paint p = Paint()
        ..color = Palette.cyan.withValues(alpha: 0.85)
        ..strokeWidth = 1.6;
      canvas.drawLine(g.$1 * s, g.$2 * s, p);
      canvas.drawCircle(g.$1 * s, 5, Paint()..color = Palette.cyan);
      canvas.drawCircle(g.$2 * s, 5, Paint()..color = Palette.cyan);
      // Ruler marks.
      final double len = (g.$2 - g.$1).distance;
      final int marks = (len / 20).floor();
      final Offset dir = len == 0 ? Offset.zero : (g.$2 - g.$1) / len;
      final Offset normal = Offset(-dir.dy, dir.dx);
      for (int i = 0; i <= marks; i++) {
        final Offset at = (g.$1 + dir * (i * 20.0)) * s;
        final double h = (i % 5 == 0 ? 9 : 5) / 1;
        canvas.drawLine(at, at + normal * h, p..strokeWidth = 1);
      }
    }

    final List<Offset>? path = lasso;
    if (path != null && path.length > 2) {
      final double s = size.width / kCanvasSize;
      final Path poly = Path()..moveTo(path.first.dx * s, path.first.dy * s);
      for (final Offset p in path.skip(1)) {
        poly.lineTo(p.dx * s, p.dy * s);
      }
      poly.close();
      canvas.drawPath(
        poly,
        Paint()
          ..color = Palette.cyan.withValues(alpha: 0.10)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        poly,
        Paint()
          ..color = Palette.cyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FramePainter old) => true;
}

/// A small preview of a frame, used in the timeline and on the home screen.
class FrameThumb extends StatelessWidget {
  const FrameThumb({
    super.key,
    required this.frame,
    this.size = 64,
    this.boxSize,
    this.radius = 10,
  });

  final Frame frame;
  final double size;
  final double? boxSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: boxSize ?? size,
      height: boxSize ?? size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: FramePainter(frame: frame, showOnion: false),
          size: Size(boxSize ?? size, boxSize ?? size),
        ),
      ),
    );
  }
}
