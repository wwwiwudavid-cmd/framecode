from pathlib import Path


def edit(path, pairs):
    p = Path(path)
    s = p.read_text(encoding='utf-8')
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit(f'{path}: expected 1 match, got {n}')
        s = s.replace(old, new)
    p.write_text(s, encoding='utf-8')


OLD = """Uint8List _blurWorker(_BlurJob job) {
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
}"""

NEW = """Uint8List _blurWorker(_BlurJob job) {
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
}"""

edit('lib/engine/raster_tools.dart', [(OLD, NEW)])
print('PATCH 3 OK')
