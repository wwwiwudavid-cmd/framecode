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


# ---------------------------------------------------------------- pubspec.yaml
edit('pubspec.yaml', [(
    "  cupertino_icons: ^1.0.8\n  image: ^4.2.0",
    "  cupertino_icons: ^1.0.8\n  ffmpeg_kit_flutter_new_min: ^4.0.0\n  image: ^4.2.0",
)])

# ----------------------------------------------------------------- samples.dart
edit('lib/samples.dart', [
    (
        "const String stickmanWalk = '''",
        r"""/// The easiest script. One order per line, with a note on each line.
const String firstScript = '''
// START HERE
// A script is a list of orders, one on each line.
// The canvas is 1000 wide and 1000 tall.
// x goes right, y goes down.

color #101820      // ink color
width 10           // line thickness

circle 500 500 200 // x, y, radius (outline)
dot 500 500 40     // x, y, radius (filled)
line 200 800 800 800

// "frame" ends this picture and starts the next one.
frame

// Change one number and run again to see what it does.
color #e53935
circle 500 500 120
frame
''';\n\nconst String stickmanWalk = '''""",
    ),
    (
        "const List<Sample> samples = <Sample>[\n  Sample('Stickman walk', stickmanWalk),",
        "const List<Sample> samples = <Sample>[\n  Sample('Start here', firstScript),\n  Sample('Stickman walk', stickmanWalk),",
    ),
])

# ------------------------------------------------------------------- frame.dart
edit('lib/models/frame.dart', [
    (
        "/// How a freehand stroke looks.\nenum BrushType { brush, pencil, crayon, marker, pen, airbrush }",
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

# ------------------------------------------------------------ raster_tools.dart
edit('lib/engine/raster_tools.dart', [
    (
        "        (strength.clamp(0.0, 1.0) * 18).round().clamp(1, 18),",
        "        (4 + strength.clamp(0.0, 1.0) * 20).round().clamp(4, 26),",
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
