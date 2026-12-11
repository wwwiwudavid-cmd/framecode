from pathlib import Path


def edit(path, pairs):
    p = Path(path)
    s = p.read_text(encoding='utf-8')
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit(f'{path}: expected 1 match, got {n} for:\n{old[:160]}')
        s = s.replace(old, new)
    p.write_text(s, encoding='utf-8')


edit('lib/models/frame.dart', [
    (
        r"""/// How a freehand stroke looks.
enum BrushType { brush, pencil, crayon, marker, pen, airbrush }""",
        r"""/// How a freehand stroke looks.
///
/// [smudge] and [blur] are brushes, not tools: you draw with them like any
/// other brush, and the app changes the paint under the stroke on release.
enum BrushType { brush, pencil, crayon, marker, pen, airbrush, smudge, blur }""",
    ),
    (
        r"""      case BrushType.airbrush:
        return 'Airbrush';
    }
  }
}""",
        r"""      case BrushType.airbrush:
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
}""",
    ),
    (
        r"""    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = erase ? const Color(0xFF000000) : color.withValues(alpha: color.a * alpha);
    if (erase) {
      paint
        ..blendMode = BlendMode.clear
        ..color = const Color(0xFF000000);
    }
""",
        r"""    // Soft brushes change pixels. They are applied when the stroke ends.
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
""",
    ),
    (
        r"""      case BrushType.airbrush:
        _grain(canvas, pts, strokeWidth * 1.5, paint, 0.16, 5);
    }""",
        r"""      case BrushType.airbrush:
        _grain(canvas, pts, strokeWidth * 1.5, paint, 0.16, 5);
      case BrushType.smudge:
      case BrushType.blur:
        // Handled on release, by RasterTools.
        break;
    }""",
    ),
])

edit('lib/engine/raster_tools.dart', [
    (
        "        (strength.clamp(0.0, 1.0) * 18).round().clamp(1, 18),",
        "        (4 + strength.clamp(0.0, 1.0) * 20).round().clamp(4, 26),",
    ),
    (
        r"""Uint8List _blurWorker(_BlurJob job) {
  final img.Image source = img.decodePng(job.png)!;
  final img.Image soft = img.gaussianBlur(source.clone(), radius: job.strength);
  final int w = source.width;
  final int h = source.height;
  final int r = job.radius;
  for (int i = 0; i + 1 < job.points.length; i += 2) {
    final int cx = job.points[i];
    final int cy = job.points[i + 1];
    final int x0 = (cx - r).clamp(0, w - 1);
    final int x1 = (cx + r).clamp(0, w - 1);
    final int y0 = (cy - r).clamp(0, h - 1);
    final int y1 = (cy + r).clamp(0, h - 1);
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final double dx = (x - cx).toDouble();
        final double dy = (y - cy).toDouble();
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d > r) continue;
        // Soft edge: full blur in the middle, nothing at the rim.
        final double t = (1 - d / r).clamp(0.0, 1.0);
        final double k = (t * t * (3 - 2 * t)).clamp(0.0, 1.0);
        final img.Pixel a = source.getPixel(x, y);
        if (a.a < 8) continue;
        final img.Pixel b = soft.getPixel(x, y);
        final double w = k * (b.a / 255);
        source.setPixelRgba(
          x,
          y,
          (a.r * (1 - w) + b.r * w).round(),
          (a.g * (1 - w) + b.g * w).round(),
          (a.b * (1 - w) + b.b * w).round(),
          a.a,
        );
      }
    }
  }
  return Uint8List.fromList(img.encodePng(source));
}""",
        r"""Uint8List _blurWorker(_BlurJob job) {
  final img.Image source = img.decodePng(job.png)!;
  final int w = source.width;
  final int h = source.height;
  final int r = job.radius;
  if (job.points.length < 2) return Uint8List.fromList(img.encodePng(source));

  // Only the area under the stroke is blurred. A full-image gaussian blur is
  // far too slow on a phone, so crop the box around the stroke first.
  int minX = w;
  int minY = h;
  int maxX = 0;
  int maxY = 0;
  for (int i = 0; i + 1 < job.points.length; i += 2) {
    if (job.points[i] < minX) minX = job.points[i];
    if (job.points[i] > maxX) maxX = job.points[i];
    if (job.points[i + 1] < minY) minY = job.points[i + 1];
    if (job.points[i + 1] > maxY) maxY = job.points[i + 1];
  }
  minX = (minX - r).clamp(0, w - 1);
  minY = (minY - r).clamp(0, h - 1);
  maxX = (maxX + r).clamp(0, w - 1);
  maxY = (maxY + r).clamp(0, h - 1);
  final int cw = maxX - minX + 1;
  final int ch = maxY - minY + 1;
  final img.Image crop = img.copyCrop(source, x: minX, y: minY, width: cw, height: ch);
  final img.Image soft = img.gaussianBlur(crop.clone(), radius: job.strength);

  for (int i = 0; i + 1 < job.points.length; i += 2) {
    final int cx = job.points[i];
    final int cy = job.points[i + 1];
    final int x0 = (cx - r).clamp(minX, maxX);
    final int x1 = (cx + r).clamp(minX, maxX);
    final int y0 = (cy - r).clamp(minY, maxY);
    final int y1 = (cy + r).clamp(minY, maxY);
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final double dx = (x - cx).toDouble();
        final double dy = (y - cy).toDouble();
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d > r) continue;
        // Soft edge: full blur in the middle, nothing at the rim.
        final double t = (1 - d / r).clamp(0.0, 1.0);
        final double k = t * t * (3 - 2 * t);
        final img.Pixel a = source.getPixel(x, y);
        final img.Pixel b = soft.getPixel(x - minX, y - minY);
        source.setPixelRgba(
          x,
          y,
          (a.r * (1 - k) + b.r * k).round().clamp(0, 255),
          (a.g * (1 - k) + b.g * k).round().clamp(0, 255),
          (a.b * (1 - k) + b.b * k).round().clamp(0, 255),
          (a.a * (1 - k) + b.a * k).round().clamp(0, 255),
        );
      }
    }
  }
  return Uint8List.fromList(img.encodePng(source));
}""",
    ),
    (
        r"""          final img.Pixel src = from.getPixel(sx, sy);
          if (src.a < 8) continue;
          final img.Pixel dst = source.getPixel(x, y);
          if (dst.a < 8) continue;
          final double a = (src.a / 255) * t;
          if (a <= 0.01) continue;
          final double keep = 1 - a;
          source.setPixelRgba(
            x,
            y,
            (src.r * a + dst.r * keep).round().clamp(0, 255),
            (src.g * a + dst.g * keep).round().clamp(0, 255),
            (src.b * a + dst.b * keep).round().clamp(0, 255),
            dst.a,
          );""",
        r"""          final img.Pixel src = from.getPixel(sx, sy);
          final img.Pixel dst = source.getPixel(x, y);
          final double a = t;
          final double keep = 1 - a;
          source.setPixelRgba(
            x,
            y,
            (src.r * a + dst.r * keep).round().clamp(0, 255),
            (src.g * a + dst.g * keep).round().clamp(0, 255),
            (src.b * a + dst.b * keep).round().clamp(0, 255),
            (src.a * a + dst.a * keep).round().clamp(0, 255),
          );""",
    ),
])

print('PATCH OK')
