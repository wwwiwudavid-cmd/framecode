import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../models/frame.dart';
import 'renderer.dart';

/// Pixel size used when a frame is flattened for the bucket, smudge or blur
/// tool. It is bigger than the 1000 unit canvas so zoomed drawing stays sharp.
const int kBakePixels = 900;

class _FillJob {
  const _FillJob(this.png, this.x, this.y, this.color, this.tolerance);

  final Uint8List png;
  final int x;
  final int y;
  final int color;
  final int tolerance;
}

class _BlurJob {
  const _BlurJob(this.png, this.points, this.radius, this.strength);

  final Uint8List png;
  final List<int> points;
  final int radius;
  final int strength;
}

class _SmudgeJob {
  const _SmudgeJob(this.png, this.points, this.radius, this.strength);

  final Uint8List png;
  final List<int> points;
  final int radius;
  final double strength;
}

/// Real pixel tools. They flatten the frame once, then change pixels, so the
/// result looks the same on screen and in the saved GIF.
class RasterTools {
  RasterTools._();

  /// Turns the shapes of a frame into one transparent image.
  static Future<ui.Image> bake(Frame frame, {int pixels = kBakePixels}) {
    return renderFrameImage(frame, pixels, background: const Color(0x00000000));
  }

  static Future<Uint8List> _png(ui.Image image) async {
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('Could not read the canvas pixels.');
    return data.buffer.asUint8List();
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo info = await codec.getNextFrame();
    return info.image;
  }

  /// Flood fill at a canvas point, like a paint bucket.
  static Future<ui.Image> fill(
    ui.Image source,
    Offset at,
    Color color, {
    required int pixels,
    double tolerance = 0.18,
  }) async {
    final Uint8List bytes = await _png(source);
    final int argb = color.toARGB32();
    final Uint8List out = await compute(
      _fillWorker,
      _FillJob(
        bytes,
        (at.dx / kCanvasSize * pixels).round(),
        (at.dy / kCanvasSize * pixels).round(),
        argb,
        (tolerance.clamp(0.0, 1.0) * 120).round(),
      ),
    );
    return _decode(out);
  }

  /// Blurs round areas along a stroke.
  static Future<ui.Image> blur(
    ui.Image source,
    List<Offset> points,
    double radius, {
    required int pixels,
    double strength = 0.5,
  }) async {
    final Uint8List bytes = await _png(source);
    final List<int> flat = <int>[];
    for (final Offset p in points) {
      flat
        ..add((p.dx / kCanvasSize * pixels).round())
        ..add((p.dy / kCanvasSize * pixels).round());
    }
    final Uint8List out = await compute(
      _blurWorker,
      _BlurJob(
        bytes,
        flat,
        (radius / kCanvasSize * pixels).round().clamp(4, 400),
        (4 + strength.clamp(0.0, 1.0) * 20).round().clamp(4, 26),
      ),
    );
    return _decode(out);
  }

  /// Pulls pixels along the stroke, like a finger on wet paint.
  static Future<ui.Image> smudge(
    ui.Image source,
    List<Offset> points,
    double radius, {
    required int pixels,
    double strength = 0.6,
  }) async {
    if (points.length < 2) return source;
    final Uint8List bytes = await _png(source);
    final List<int> flat = <int>[];
    for (final Offset p in points) {
      flat
        ..add((p.dx / kCanvasSize * pixels).round())
        ..add((p.dy / kCanvasSize * pixels).round());
    }
    final Uint8List out = await compute(
      _smudgeWorker,
      _SmudgeJob(
        bytes,
        flat,
        (radius / kCanvasSize * pixels).round().clamp(2, 400),
        strength.clamp(0.05, 0.95),
      ),
    );
    return _decode(out);
  }
}

Uint8List _fillWorker(_FillJob job) {
  final img.Image image = img.decodePng(job.png)!;
  final int w = image.width;
  final int h = image.height;
  final int sx = job.x.clamp(0, w - 1);
  final int sy = job.y.clamp(0, h - 1);
  final img.Pixel seed = image.getPixel(sx, sy);
  final int sr = seed.r.toInt();
  final int sg = seed.g.toInt();
  final int sb = seed.b.toInt();
  final int sa = seed.a.toInt();
  final int tol = job.tolerance;

  bool matches(int x, int y) {
    final img.Pixel p = image.getPixel(x, y);
    return (p.r - sr).abs() <= tol &&
        (p.g - sg).abs() <= tol &&
        (p.b - sb).abs() <= tol &&
        (p.a - sa).abs() <= tol;
  }

  final Uint8List seen = Uint8List(w * h);
  final List<int> stack = <int>[sy * w + sx];
  final int cr = (job.color >> 16) & 0xFF;
  final int cg = (job.color >> 8) & 0xFF;
  final int cb = job.color & 0xFF;
  while (stack.isNotEmpty) {
    final int index = stack.removeLast();
    if (seen[index] == 1) continue;
    final int x = index % w;
    final int y = index ~/ w;
    if (!matches(x, y)) continue;
    seen[index] = 1;
    image.setPixelRgba(x, y, cr, cg, cb, 255);
    if (x > 0) stack.add(index - 1);
    if (x < w - 1) stack.add(index + 1);
    if (y > 0) stack.add(index - w);
    if (y < h - 1) stack.add(index + w);
  }
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _blurWorker(_BlurJob job) {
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
}

Uint8List _smudgeWorker(_SmudgeJob job) {
  final img.Image source = img.decodePng(job.png)!;
  final img.Image from = source.clone();
  final int w = source.width;
  final int h = source.height;
  final int r = job.radius;
  final double t = job.strength;
  final List<int> pts = job.points;

  for (int i = 0; i + 3 < pts.length; i += 2) {
    final int ax = pts[i];
    final int ay = pts[i + 1];
    final int bx = pts[i + 2];
    final int by = pts[i + 3];
    final int dx = bx - ax;
    final int dy = by - ay;
    final double dist = math.sqrt((dx * dx + dy * dy).toDouble());
    if (dist < 1) continue;
    final int step = (r ~/ 2).clamp(1, 24);
    final int stamps = (dist / step).ceil().clamp(1, 40);
    for (int s = 1; s <= stamps; s++) {
      final double f = s / stamps;
      final int cx = (ax + dx * f).round();
      final int cy = (ay + dy * f).round();
      final int shiftX = (dx * f).round();
      final int shiftY = (dy * f).round();
      for (int oy = -r; oy <= r; oy++) {
        final int y = cy + oy;
        if (y < 0 || y >= h) continue;
        for (int ox = -r; ox <= r; ox++) {
          final int x = cx + ox;
          if (x < 0 || x >= w) continue;
          if (ox * ox + oy * oy > r * r) continue;
          final int sx = (x - shiftX).clamp(0, w - 1);
          final int sy = (y - shiftY).clamp(0, h - 1);
          final img.Pixel src = from.getPixel(sx, sy);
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
          );
        }
      }
    }
  }
  return Uint8List.fromList(img.encodePng(source));
}
