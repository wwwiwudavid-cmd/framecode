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

SOFT = """  void _cancelStroke() {
    if (_live != null || _lasso != null) {
      setState(() {
        _live = null;
        _lasso = null;
      });
    }
  }

  /// Smudge and blur are brushes. They change pixels, not shapes.
  bool get _softBrush => _tool == Tool.brush && _brush.isSoft;"""

SOFT_OLD = """  void _cancelStroke() {
    if (_live != null || _lasso != null || _rasterPath != null) {
      setState(() {
        _live = null;
        _lasso = null;
        _rasterPath = null;
      });
    }
  }"""

BEGIN_OLD = """      case Tool.text:
        _askText(p);
      case Tool.smudge:
      case Tool.blur:
        _pushUndo();
        setState(() => _rasterPath = <Offset>[p]);
    }
  }"""

BEGIN_NEW = """      case Tool.text:
        _askText(p);
    }
  }"""

MOVE_OLD = """      case Tool.smudge:
      case Tool.blur:
        final List<Offset>? path = _rasterPath;
        if (path == null) return;
        if ((p - path.last).distance < 2 + _width / 2) return;
        setState(() => path.add(p));
      case Tool.bucket:
      case Tool.text:
        break;
    }
  }"""

MOVE_NEW = """      case Tool.bucket:
      case Tool.text:
        break;
    }
  }"""

END_OLD = """        if (points == null || points.isEmpty) return;
        setState(() {
          _frame.ops.add("""

END_NEW = """        if (points == null || points.isEmpty) return;
        if (_softBrush) {
          _applyRaster(points);
          return;
        }
        setState(() {
          _frame.ops.add("""

END2_OLD = """      case Tool.smudge:
      case Tool.blur:
        final List<Offset>? path = _rasterPath;
        setState(() => _rasterPath = null);
        if (path != null && path.isNotEmpty) _applyRaster(path);
      case Tool.bucket:
      case Tool.text:
        break;"""

END2_NEW = """      case Tool.bucket:
      case Tool.text:
        break;"""

RASTER_OLD = """  void _applyRaster(List<Offset> path) {
    final double radius = math.max(12, _width * 2.2);
    if (_tool == Tool.smudge) {"""

RASTER_NEW = """  void _applyRaster(List<Offset> path) {
    final double radius = math.max(14, _width * 2);
    if (_brush == BrushType.smudge) {"""

DOCK_OLD = """          _dockTool(Tool.text, Icons.title, 'Text'),
          _dockTool(Tool.smudge, Icons.water_drop_outlined, 'Smudge'),
          _dockTool(Tool.blur, Icons.blur_on, 'Blur'),
        ],"""

DOCK_NEW = """          _dockTool(Tool.text, Icons.title, 'Text'),
        ],"""

RAIL_OLD = """          if (_tool == Tool.bucket || _tool == Tool.smudge || _tool == Tool.blur)
            _railItem(
              icon: _tool == Tool.bucket ? Icons.opacity : Icons.tune,
              label: _tool == Tool.bucket ? 'TIGHTNESS' : 'STRENGTH',
              onTap: _openStrength,
            ),
          _railItem(icon: Icons.circle_outlined, label: 'SIZE', onTap: _openSize),
          if (_tool != Tool.eraser && _tool != Tool.smudge && _tool != Tool.blur)
            _railColor(),"""

RAIL_NEW = """          if (_tool == Tool.bucket || _softBrush)
            _railItem(
              icon: _tool == Tool.bucket ? Icons.opacity : Icons.tune,
              label: _tool == Tool.bucket ? 'TIGHTNESS' : 'STRENGTH',
              onTap: _openStrength,
            ),
          _railItem(icon: Icons.circle_outlined, label: 'SIZE', onTap: _openSize),
          if (_tool != Tool.eraser && !_softBrush) _railColor(),"""

OVER_OLD = """                    if (_rasterPath != null && _rasterPath!.length > 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _BrushAreaPainter(
                              points: _rasterPath!,"""

OVER_NEW = """                    if (_softBrush && _live != null && _live!.length > 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _BrushAreaPainter(
                              points: _live!,"""

edit(E, [
    ("import '../engine/raster_tools.dart';",
     "import '../engine/raster_tools.dart'\nimport '../engine/video_export.dart';"),
    ('enum Tool { brush, eraser, ruler, lasso, bucket, text, smudge, blur }',
     'enum Tool { brush, eraser, ruler, lasso, bucket, text }'),
    ('  List<Offset>? _rasterPath;\n', ''),
    (SOFT_OLD, SOFT),
    (BEGIN_OLD, BEGIN_NEW),
    (MOVE_OLD, MOVE_NEW),
    (END_OLD, END_NEW),
    (END2_OLD, END2_NEW),
    (RASTER_OLD, RASTER_NEW),
    (DOCK_OLD, DOCK_NEW),
    (RAIL_OLD, RAIL_NEW),
    (OVER_OLD, OVER_NEW),
])

print('PATCH 4 OK')
