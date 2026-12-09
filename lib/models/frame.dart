import 'dart:ui';

/// All drawing happens in a fixed square space. The view and the exporter
/// scale this space to the real pixel size, so a script looks the same on
/// every screen.
const double kCanvasSize = 1000;

/// One drawing instruction. Hand strokes and code commands share this type,
/// so a frame can mix both.
abstract class DrawOp {
  const DrawOp();

  void paint(Canvas canvas, Size size);
}

/// A freehand stroke made of points.
class StrokeOp extends DrawOp {
  StrokeOp({required this.points, required this.color, required this.width});

  final List<Offset> points;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final double s = size.width / kCanvasSize;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = width * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (points.length == 1) {
      canvas.drawCircle(points.first * s, width * s / 2, paint..style = PaintingStyle.fill);
      return;
    }

    final Path path = Path()..moveTo(points.first.dx * s, points.first.dy * s);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx * s, points[i].dy * s);
    }
    canvas.drawPath(path, paint);
  }
}

class LineOp extends DrawOp {
  const LineOp(this.a, this.b, this.color, this.width);

  final Offset a;
  final Offset b;
  final Color color;
  final double width;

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

class PolyOp extends DrawOp {
  const PolyOp(this.points, this.color, this.width, {this.closed = false});

  final List<Offset> points;
  final Color color;
  final double width;
  final bool closed;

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
  void paint(Canvas canvas, Size size) {
    final double s = size.width / kCanvasSize;
    final ParagraphBuilder builder = ParagraphBuilder(
      ParagraphStyle(fontSize: this.size * s, textAlign: TextAlign.left),
    )
      ..pushStyle(TextStyle(color: color))
      ..addText(text);
    final Paragraph paragraph = builder.build()
      ..layout(ParagraphConstraints(width: size.width));
    canvas.drawParagraph(paragraph, position * s);
  }
}

/// One frame of the animation.
class Frame {
  Frame({List<DrawOp>? ops}) : ops = ops ?? <DrawOp>[];

  final List<DrawOp> ops;

  bool get isEmpty => ops.isEmpty;

  Frame copy() => Frame(ops: List<DrawOp>.of(ops));
}
