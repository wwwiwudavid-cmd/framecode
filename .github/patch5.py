from pathlib import Path


def edit(path, pairs):
    p = Path(path)
    s = p.read_text(encoding='utf-8')
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit(f'{path}: expected 1 match, got {n} for:\n{old[:120]}')
        s = s.replace(old, new)
    p.write_text(s, encoding='utf-8')


E = 'lib/screens/editor_screen.dart'

PREVIEW_OLD = """    canvas.save();
    canvas.scale(s);
    StrokeOp(
      points: pts,
      color: color,
      width: width.clamp(3, 16),
      brush: brush,
    ).paint(canvas, const Size(1000, 1000));
    canvas.restore();"""

PREVIEW_NEW = """    canvas.save();
    canvas.scale(s);
    final double w = width.clamp(3, 16);
    if (brush.isSoft) {
      // Soft brushes change pixels, so the picker shows a soft grey band.
      canvas.drawPath(
        Path()
          ..moveTo(pts.first.dx, pts.first.dy)
          ..addPolygon(pts, false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 2.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
          ..color = color.withValues(alpha: 0.35),
      );
    } else {
      StrokeOp(
        points: pts,
        color: color,
        width: w,
        brush: brush,
      ).paint(canvas, const Size(1000, 1000));
    }
    canvas.restore();"""

CANVAS_OLD = """                        child: CustomPaint(
                          painter: FramePainter(
                            frame: _frame,"""

CANVAS_NEW = """                        child: RepaintBoundary(
                          child: CustomPaint(
                          painter: FramePainter(
                            frame: _frame,"""

CLOSE_OLD = """                              preview: _shapeFrom != null && _shapeTo != null && _makeShape(_shapeFrom!, _shapeTo!) != null
                                  ? _makeShape(_shapeFrom!, _shapeTo!)
                                  : null,
                            ),
                          ),
                        ),"""

CLOSE_NEW = """                              preview: _shapeFrom != null && _shapeTo != null && _makeShape(_shapeFrom!, _shapeTo!) != null
                                  ? _makeShape(_shapeFrom!, _shapeTo!)
                                  : null,
                            ),
                          ),
                          ),
                        ),"""

edit(E, [
    ("import '../engine/raster_tools.dart'\nimport '../engine/video_export.dart';",
     "import '../engine/raster_tools.dart';\nimport '../engine/video_export.dart';"),
    ("                    Text(\n                      'Smooth strokes, no cracks. Pick the feel you want.',",
     "                    Text(\n                      'Smooth strokes, no cracks. Smudge and Blur change the paint under your finger.',"),
    (PREVIEW_OLD, PREVIEW_NEW),
    (CANVAS_OLD, CANVAS_NEW),
    (CLOSE_OLD, CLOSE_NEW),
])

print('PATCH 5 OK')
