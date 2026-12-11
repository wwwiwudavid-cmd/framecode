import 'dart:math' as math;
import 'dart:ui';

/// All drawing happens in a fixed square space. The view and the exporter
/// scale this space to the real pixel size, so a script looks the same on
/// every screen.
const double kCanvasSize = 1000;

/// How a freehand stroke looks.
///
/// [smudge] and [blur] are brushes, not tools: you draw with them like any
/// other brush, and the app changes the paint under the stroke on release.
enum BrushType { brush, pencil, crayon, marker, pen, airbrush, smudge, blur }

extension BrushTypeName on BrushType {
  String get label {
    switch (this) {
      case BrushType.brush:
        return 'Brush';
      case BrushType.pencil:
        return 'Pencil';
      case BrushType.crayon:
        return 'Crayon';
      case BrushType.marker:
        return 'Marker';
      case BrushType.pen:
        return 'Pen';
      case BrushType.airbrush:
        return 'Airbrush';
      case BrushType.smudge:
        return 'Smudge';
      case BrushType.blur:
        return 'Blur';
    }
  }

  /// Soft brushes work on the pixels of the frame, so the live preview draws
  /// a light hint and the real change happens when the finger lifts.
  bool get isSoft => this == BrushType.smudge || this == BrushType.blur;
}

/// One drawing instruction. Hand strokes and code commands share this type,
/// so a frame can mix both.
abstract class DrawOp {
  const DrawOp();

  void paint(Canvas canvas, Size size);

  DrawOp translated(Offset delta);

  /// Points that decide if a lasso caught this shape.
  List<Offset> get anchors;
}

/// A freehand stroke made of points.
class StrokeOp extends DrawOp {
  const StrokeOp({
    required this.points,
    required this.color,
    required this.width,
    this.brush = BrushType.brush,
    this.alpha = 1.0,
    this.erase = false,
  });

  final List<Offset> points;
  final Color color;
  final double width;
  final BrushType brush;
  final double alpha;
  final bool erase;

  @override
  List<Offset> get anchors => points;

  @override
  StrokeOp translated(Offset delta) {
    return StrokeOp(
      points: points.map((Offset p) => p + delta).toList(),
      color: color,
      width: width,
      brush: brush,
      alpha: alpha,
      erase: erase,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final double s = size.width / kCanvasSize;
    // Width in canvas units, scaled once below.
    final double strokeWidth = math.max(0.8, width * s);
    final List<Offset> pts = points.map((Offset p) => p * s).toList();

    // Soft brushes change pixels. They are applied when the stroke ends.
    if (brush.isSoft) return;

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = erase ? const Color(0xFF000000) : color.withValues(alpha: color.a * alpha);
    if (erase) {
      paint
        ..blendMode = BlendMode.clear
        ..color = const Color(0xFF000000);
    }

    // One tap is a round dot, not a ring. A stroke path with no length draws
    // only an outline, so a dot needs a filled circle.
    if (pts.length == 1) {
      canvas.drawCircle(
        pts.first,
        strokeWidth / 2,
        Paint()
          ..style = PaintingStyle.fill
          ..color = paint.color
          ..blendMode = erase ? BlendMode.clear : BlendMode.srcOver,
      );
      return;
    }

    switch (brush) {
      case BrushType.brush:
        canvas.drawPath(_smooth(pts), paint..strokeWidth = strokeWidth);
      case BrushType.pen:
        canvas.drawPath(
          _smooth(pts),
          paint
            ..strokeWidth = strokeWidth * 0.82
            ..strokeCap = StrokeCap.round,
        );
      case BrushType.marker:
        canvas.drawPath(
          _smooth(pts),
          paint
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.square
            ..strokeJoin = StrokeJoin.bevel
            ..color = (erase ? const Color(0xFF000000) : color.withValues(alpha: 0.45 * alpha)),
        );
      case BrushType.pencil:
        canvas.drawPath(
          _smooth(pts),
          paint
            ..strokeWidth = strokeWidth * 0.62
            ..color = erase ? const Color(0xFF000000) : color.withValues(alpha: 0.62 * alpha),
        );
        _grain(canvas, pts, strokeWidth * 0.55, paint, 0.55, 3);
      case BrushType.crayon:
        _grain(canvas, pts, strokeWidth, paint, 0.42, 7);
      case BrushType.airbrush:
        _grain(canvas, pts, strokeWidth * 1.5, paint, 0.16, 5);
      case BrushType.smudge:
      case BrushType.blur:
        // Handled on release, by RasterTools.
        break;
    }
  }

  /// Points are pushed through a quadratic curve so fast movement makes a
  /// smooth line, not a cracked one.
  Path _smooth(List<Offset> pts) {
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) {
      path.addOval(Rect.fromCircle(center: pts.first, radius: 0.4));
      return path;
    }
    if (pts.length == 2) {
      path.lineTo(pts[1].dx, pts[1].dy);
      return path;
    }
    for (int i = 1; i < pts.length - 1; i++) {
      final Offset mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  /// Small dots along the stroke give pencil, crayon and airbrush their grain.
  void _grain(Canvas canvas, List<Offset> pts, double spread, Paint paint, double dotAlpha, int perPoint) {
    final math.Random random = math.Random(points.length * 7919 + width.round());
    final Paint dot = Paint()
      ..style = PaintingStyle.fill
      ..color = (erase ? const Color(0xFF000000) : color).withValues(alpha: dotAlpha * alpha)
      ..blendMode = erase ? BlendMode.clear : BlendMode.srcOver;
    for (int i = 0; i < pts.length; i++) {
      for (int k = 0; k < perPoint; k++) {
        final double dx = (random.nextDouble() - 0.5) * spread;
        final double dy = (random.nextDouble() - 0.5) * spread;
        final double r = spread * (0.08 + random.nextDouble() * 0.10);
        canvas.drawCircle(pts[i] + Offset(dx, dy), r, dot);
      }
    }
  }
}

class LineOp extends DrawOp {
  const LineOp(this.a, this.b, this.color, this.width);

  final Offset a;
  final Offset b;
  final Color color;
  final double width;

  @override
  List<Offset> get anchors => <Offset>[a, b];

  @override
  LineOp translated(Offset delta) => LineOp(a + delta, b + delta, color, width);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / kCanvasSize;
    canvas.drawLine(
      a * s,
      b * s,
      Paint()
        ..color = color
        ..strokeWidth = width * s
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }
}

class CircleOp extends DrawOp {
  const CircleOp(this.center, this.radius, this.color, this.width, {this.fill = false});

  final Offset center;
  final double radius;
  final Color color;
  final double width;
  final bool fill;

  @override
  List<Offset> get anchors => <Offset>[center];

  @override
  CircleOp translated(Offset delta) => CircleOp(center + delta, radius, color, width, fill: fill);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / kCanvasSize;
    canvas.drawCircle(
      center * s,
      radius * s,
      Paint()
        ..color = color
        ..strokeWidth = width * s
        ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke,
    );
  }
}

class RectOp extends DrawOp {
  const RectOp(this.rect, this.color, this.width, {this.fill = false});

  final Rect rect;
  final Color color;
  final double width;
  final bool fill;

  @override
  List<Offset> get anchors => <Offset>[rect.center];

  @override
  RectOp translated(Offset delta) => RectOp(rect.shift(delta), color, width, fill: fill);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / kCanvasSize;
    canvas.drawRect(
      Rect.fromLTWH(rect.left * s, rect.top * s, rect.width * s, rect.height * s),
      Paint()
        ..color = color
        ..strokeWidth = width * s
        ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke,
    );
  }
}

class OvalOp extends DrawOp {
  const OvalOp(this.rect, this.color, this.width, {this.fill = false});

  final Rect rect;
  final Color color;
  final double width;
  final bool fill;

  @override
  List<Offset> get anchors => <Offset>[rect.center];

  @override
  OvalOp translated(Offset delta) => OvalOp(rect.shift(delta), color, width, fill: fill);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / kCanvasSize;
    canvas.drawOval(
      Rect.fromLTWH(rect.left * s, rect.top * s, rect.width * s, rect.height * s),
      Paint()
        ..color = color
        ..strokeWidth = width * s
        ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke,
    );
  }
}

class PolyOp extends DrawOp {
  const PolyOp(this.points, this.color, this.width, {this.closed = false});

  final List<Offset> points;
  final Color color;
  final double width;
  final bool closed;

  @override
  List<Offset> get anchors => points;

  @override
  PolyOp translated(Offset delta) =>
      PolyOp(points.map((Offset p) => p + delta).toList(), color, width, closed: closed);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final double s = size.width / kCanvasSize;
    final Path path = Path()..moveTo(points.first.dx * s, points.first.dy * s);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx * s, points[i].dy * s);
    }
    if (closed) path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = width * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }
}

class TextOp extends DrawOp {
  const TextOp(this.position, this.text, this.size, this.color);

  final Offset position;
  final String text;
  final double size;
  final Color color;

  @override
  List<Offset> get anchors => <Offset>[position];

  @override
  TextOp translated(Offset delta) => TextOp(position + delta, text, size, color);

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final double s = canvasSize.width / kCanvasSize;
    final ParagraphBuilder builder = ParagraphBuilder(
      ParagraphStyle(fontSize: size * s, textAlign: TextAlign.left),
    )
      ..pushStyle(TextStyle(color: color))
      ..addText(text);
    final Paragraph paragraph = builder.build()..layout(ParagraphConstraints(width: canvasSize.width));
    canvas.drawParagraph(paragraph, position * s);
  }
}

/// One frame of the animation. A frame holds vector shapes, or one flat image
/// after the bucket, smudge or blur tool bakes it.
class Frame {
  Frame({List<DrawOp>? ops, this.base}) : ops = ops ?? <DrawOp>[];

  final List<DrawOp> ops;

  /// Flattened pixels from a raster tool. Drawn under [ops].
  Image? base;

  bool get isEmpty => ops.isEmpty && base == null;

  Frame copy() => Frame(ops: List<DrawOp>.of(ops), base: base);

  void clear() {
    ops.clear();
    base = null;
  }
}
