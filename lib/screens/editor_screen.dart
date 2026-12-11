import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/exporter.dart';
import '../engine/raster_tools.dart';
import '../engine/video_export.dart';
import '../models/frame.dart';
import '../models/media.dart';
import '../models/project.dart';
import '../ui/kit.dart';
import '../widgets/canvas_view.dart';
import '../widgets/timeline.dart';
import 'code_screen.dart';

enum Tool { brush, eraser, ruler, lasso, bucket, text }

/// The shapes the ruler tool can draw.
enum RulerShape { line, circle, box, star, oval }

extension RulerShapeName on RulerShape {
  String get label {
    switch (this) {
      case RulerShape.line:
        return 'Line';
      case RulerShape.circle:
        return 'Circle';
      case RulerShape.box:
        return 'Box';
      case RulerShape.star:
        return 'Star';
      case RulerShape.oval:
        return 'Oval';
    }
  }

  IconData get icon {
    switch (this) {
      case RulerShape.line:
        return Icons.horizontal_rule;
      case RulerShape.circle:
        return Icons.circle_outlined;
      case RulerShape.box:
        return Icons.crop_square;
      case RulerShape.star:
        return Icons.star_outline;
      case RulerShape.oval:
        return Icons.panorama_fish_eye;
    }
  }
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.project});

  final Project project;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _Snap {
  _Snap(this.ops, this.base);

  final List<DrawOp> ops;
  final ui.Image? base;
}

class _EditorScreenState extends State<EditorScreen> {
  static const List<Color> _palette = <Color>[
    Color(0xFF101820),
    Color(0xFFFFFFFF),
    Color(0xFFE53935),
    Color(0xFFFB8C00),
    Color(0xFFFDD835),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
    Color(0xFFEC407A),
    Color(0xFF6D4C41),
    Color(0xFF757575),
    Color(0xFF00BCD4),
    Color(0xFF7CB342),
    Color(0xFFFF7043),
    Color(0xFF5C6BC0),
    Color(0xFFFFB74D),
    Color(0xFF26A69A),
    Color(0xFFAB47BC),
  ];

  late List<Frame> _frames;
  late int _fps;
  late Color _paper;

  int _index = 0;
  Tool _tool = Tool.brush;
  BrushType _brush = BrushType.brush;
  Color _color = const Color(0xFF101820);
  double _width = 10;
  double _alpha = 1;
  double _strength = 0.7;
  RulerShape _rulerShape = RulerShape.line;
  Offset? _shapeFrom;
  Offset? _shapeTo;
  bool _onion = true;
  bool _grid = false;
  bool _hide = false;
  bool _playing = false;
  bool _busy = false;
  String _busyLabel = 'Working...';
  int _exportDone = 0;
  int _exportTotal = 0;

  double _zoom = 1;
  Offset _pan = Offset.zero;

  final Map<int, Offset> _pointers = <int, Offset>{};
  double _pinchStartDist = 0;
  double _pinchStartZoom = 1;
  Offset _pinchStartPan = Offset.zero;
  Offset _pinchStartFocal = Offset.zero;
  bool _panned = false;

  List<Offset>? _live;
  List<Offset>? _lasso;
  final Set<int> _selection = <int>{};
  bool _moving = false;
  Offset _moveFrom = Offset.zero;
  List<DrawOp>? _moveBase;

  Timer? _timer;
  final List<_Snap> _undo = <_Snap>[];
  final List<_Snap> _redo = <_Snap>[];
  List<DrawOp>? _clipboard;
  String? _lastCode;

  Frame get _frame => _frames[_index];

  @override
  void initState() {
    super.initState();
    _frames = widget.project.frames;
    _fps = widget.project.fps;
    _paper = widget.project.background;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  void _togglePlay() {
    if (_playing) {
      _stop();
    } else {
      _start();
    }
  }

  void _start() {
    if (_frames.length < 2) {
      _toast('Add a second frame to play.');
      return;
    }
    _timer?.cancel();
    setState(() => _playing = true);
    _timer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round()), (Timer _) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % _frames.length);
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() => _playing = false);
  }

  // ---------------------------------------------------------------------------
  // Stage geometry
  // ---------------------------------------------------------------------------

  Rect _paperRect(Size stage) {
    final double base = math.min(stage.width, stage.height) * 0.94;
    final double side = base * _zoom;
    return Rect.fromCenter(
      center: stage.center(Offset.zero) + _pan,
      width: side,
      height: side,
    );
  }

  Offset? _toCanvas(Offset local, Size stage) {
    final Rect r = _paperRect(stage);
    if (local.dx < r.left || local.dx > r.right || local.dy < r.top || local.dy > r.bottom) {
      return null;
    }
    return Offset(
      (local.dx - r.left) / r.width * kCanvasSize,
      (local.dy - r.top) / r.width * kCanvasSize,
    );
  }

  // ---------------------------------------------------------------------------
  // Pointers: one finger draws, two fingers zoom and pan
  // ---------------------------------------------------------------------------

  void _pointerDown(PointerDownEvent e, Size stage) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      _cancelStroke();
      _panned = true;
      _beginPinch(stage);
      return;
    }
    if (_panned) return;
    final Offset? p = _toCanvas(e.localPosition, stage);
    if (p == null) {
      if (_selection.isNotEmpty) setState(() => _selection.clear());
      return;
    }
    if (_playing) _stop();
    _drawBegin(p);
  }

  void _pointerMove(PointerMoveEvent e, Size stage) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      _updatePinch(stage);
      return;
    }
    if (_panned) return;
    final Offset? p = _toCanvas(e.localPosition, stage);
    if (p == null) return;
    _drawMove(p);
  }

  void _pointerUp(PointerEvent e, Size stage) {
    _pointers.remove(e.pointer);
    if (_pointers.length >= 2) return;
    if (_pointers.isNotEmpty) return;
    if (_panned) {
      _panned = false;
      _cancelStroke();
      return;
    }
    _drawEnd();
  }

  void _beginPinch(Size stage) {
    final List<Offset> ps = _pointers.values.toList();
    if (ps.length < 2) return;
    _pinchStartDist = (ps[0] - ps[1]).distance;
    _pinchStartZoom = _zoom;
    _pinchStartPan = _pan;
    _pinchStartFocal = (ps[0] + ps[1]) / 2;
  }

  void _updatePinch(Size stage) {
    final List<Offset> ps = _pointers.values.toList();
    if (ps.length < 2) return;
    final double dist = (ps[0] - ps[1]).distance;
    final Offset focal = (ps[0] + ps[1]) / 2;
    if (_pinchStartDist < 1) return;
    final double ratio = dist / _pinchStartDist;
    final double nextZoom = (_pinchStartZoom * ratio).clamp(0.25, 40.0);
    final Offset center = stage.center(Offset.zero);
    final Offset startRel = _pinchStartFocal - center - _pinchStartPan;
    setState(() {
      _zoom = nextZoom;
      _pan = focal - center - startRel * (nextZoom / _pinchStartZoom);
    });
  }

  // ---------------------------------------------------------------------------
  // Drawing
  // ---------------------------------------------------------------------------

  void _pushUndo() {
    _undo.add(_Snap(List<DrawOp>.of(_frame.ops), _frame.base));
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void _cancelStroke() {
    if (_live != null || _lasso != null) {
      setState(() {
        _live = null;
        _lasso = null;
      });
    }
  }

  /// Smudge and blur are brushes. They change pixels, not shapes.
  bool get _softBrush => _tool == Tool.brush && _brush.isSoft;

  void _drawBegin(Offset p) {
    switch (_tool) {
      case Tool.brush:
      case Tool.eraser:
        _pushUndo();
        setState(() {
          _live = <Offset>[p];
        });
      case Tool.ruler:
        _pushUndo();
        setState(() {
          _shapeFrom = p;
          _shapeTo = p;
        });
      case Tool.lasso:
        if (_selection.isNotEmpty && _insideSelection(p)) {
          _pushUndo();
          _moving = true;
          _moveFrom = p;
          _moveBase = List<DrawOp>.of(_frame.ops);
          _lasso = null;
        } else {
          _selection.clear();
          _lasso = <Offset>[p];
        }
        setState(() {});
      case Tool.bucket:
        _fillAt(p);
      case Tool.text:
        _askText(p);
    }
  }

  void _drawMove(Offset p) {
    switch (_tool) {
      case Tool.brush:
      case Tool.eraser:
        final List<Offset>? live = _live;
        if (live == null) return;
        if ((p - live.last).distance < 1.2) return;
        setState(() => live.add(p));
      case Tool.ruler:
        if (_shapeFrom == null) return;
        if ((p - (_shapeTo ?? _shapeFrom!)).distance < 1.2) return;
        setState(() => _shapeTo = p);
      case Tool.lasso:
        if (_moving) {
          final Offset d = p - _moveFrom;
          final List<DrawOp> base = _moveBase!;
          final List<DrawOp> next = <DrawOp>[];
          for (int i = 0; i < base.length; i++) {
            next.add(_selection.contains(i) ? base[i].translated(d) : base[i]);
          }
          setState(() {
            _frame.ops
              ..clear()
              ..addAll(next);
          });
        } else {
          final List<Offset>? path = _lasso;
          if (path == null) return;
          if ((p - path.last).distance < 3) return;
          setState(() => path.add(p));
        }
      case Tool.bucket:
      case Tool.text:
        break;
    }
  }

  void _drawEnd() {
    switch (_tool) {
      case Tool.brush:
      case Tool.eraser:
        final List<Offset>? points = _live;
        setState(() {
          _live = null;
        });
        if (points == null || points.isEmpty) return;
        if (_softBrush) {
          _applyRaster(points);
          return;
        }
        setState(() {
          _frame.ops.add(
            StrokeOp(
              points: List<Offset>.of(points),
              color: _color,
              width: _width,
              brush: _tool == Tool.eraser ? BrushType.brush : _brush,
              alpha: _tool == Tool.eraser ? 1 : _alpha,
              erase: _tool == Tool.eraser,
            ),
          );
        });
      case Tool.ruler:
        final Offset? a = _shapeFrom;
        final Offset? b = _shapeTo;
        setState(() {
          _shapeFrom = null;
          _shapeTo = null;
        });
        if (a == null || b == null) return;
        final DrawOp? shape = _makeShape(a, b);
        if (shape != null) setState(() => _frame.ops.add(shape));
      case Tool.lasso:
        if (_moving) {
          setState(() {
            _moving = false;
            _moveBase = null;
          });
        } else {
          _finishLasso();
        }
      case Tool.bucket:
      case Tool.text:
        break;
    }
  }

  /// Builds the shape the ruler tool draws between the start and the finger.
  DrawOp? _makeShape(Offset a, Offset b) {
    switch (_rulerShape) {
      case RulerShape.line:
        return LineOp(a, b, _color, _width);
      case RulerShape.circle:
        return CircleOp(a, (b - a).distance, _color, _width);
      case RulerShape.box:
        return RectOp(Rect.fromPoints(a, b), _color, _width);
      case RulerShape.oval:
        return OvalOp(Rect.fromPoints(a, b), _color, _width);
      case RulerShape.star:
        final double r = (b - a).distance;
        if (r < 2) return null;
        final List<Offset> pts = <Offset>[];
        for (int i = 0; i < 10; i++) {
          final double rad = i.isEven ? r : r * 0.42;
          final double ang = -math.pi / 2 + i * math.pi / 5;
          pts.add(a + Offset(math.cos(ang), math.sin(ang)) * rad);
        }
        return PolyOp(pts, _color, _width, closed: true);
    }
  }

  void _finishLasso() {
    final List<Offset>? poly = _lasso;
    setState(() => _lasso = null);
    if (poly == null || poly.length < 3) return;
    final Set<int> found = <int>{};
    for (int i = 0; i < _frame.ops.length; i++) {
      if (_frame.ops[i].anchors.any((Offset p) => _inside(p, poly))) found.add(i);
    }
    setState(() {
      _selection
        ..clear()
        ..addAll(found);
    });
    if (found.isEmpty) _toast('Nothing inside the lasso.');
  }

  bool _inside(Offset p, List<Offset> poly) {
    bool inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final Offset a = poly[i];
      final Offset b = poly[j];
      if (((a.dy > p.dy) != (b.dy > p.dy)) &&
          (p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx)) {
        inside = !inside;
      }
    }
    return inside;
  }

  bool _insideSelection(Offset p) {
    for (int i = 0; i < _frame.ops.length; i++) {
      if (!_selection.contains(i)) continue;
      if (_frame.ops[i].anchors.any((Offset a) => (a - p).distance < 40)) return true;
    }
    // Also allow a drag from the middle of the selected shapes.
    final List<Offset> anchors = <Offset>[
      for (int i = 0; i < _frame.ops.length; i++)
        if (_selection.contains(i)) ..._frame.ops[i].anchors,
    ];
    if (anchors.length < 3) return false;
    return _inside(p, anchors);
  }

  // ---------------------------------------------------------------------------
  // Raster tools
  // ---------------------------------------------------------------------------

  Future<void> _rasterize(
    Future<ui.Image> Function(ui.Image base) work, {
    String label = 'Working...',
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      final ui.Image baked = (_frame.base != null && _frame.ops.isEmpty)
          ? _frame.base!
          : await RasterTools.bake(_frame);
      final ui.Image result = await work(baked);
      if (!mounted) return;
      setState(() {
        _frame.base = result;
        _frame.ops.clear();
        _selection.clear();
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('That tool failed. $e');
    }
  }

  void _fillAt(Offset p) {
    _pushUndo();
    _rasterize(
      (ui.Image base) => RasterTools.fill(
        base,
        p,
        _color,
        pixels: base.width,
        tolerance: 0.04 + _strength * 0.25,
      ),
      label: 'Filling...',
    );
  }

  void _applyRaster(List<Offset> path) {
    final double radius = math.max(14, _width * 2);
    if (_brush == BrushType.smudge) {
      _rasterize(
        (ui.Image base) => RasterTools.smudge(
          base,
          path,
          radius,
          pixels: base.width,
          strength: _strength,
        ),
        label: 'Smudging...',
      );
    } else {
      _rasterize(
        (ui.Image base) => RasterTools.blur(
          base,
          path,
          radius,
          pixels: base.width,
          strength: _strength,
        ),
        label: 'Blurring...',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Text
  // ---------------------------------------------------------------------------

  Future<void> _askText(Offset at) async {
    final TextEditingController controller = TextEditingController();
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF0E1730),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Add text'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(fontSize: 18),
          decoration: const InputDecoration(hintText: 'Type here'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    _pushUndo();
    setState(() {
      _frame.ops.add(TextOp(at, text.trim(), 64, _color));
    });
  }

  // ---------------------------------------------------------------------------
  // Undo, redo, clipboard
  // ---------------------------------------------------------------------------

  void _undoEdit() {
    if (_undo.isEmpty) return;
    setState(() {
      _redo.add(_Snap(List<DrawOp>.of(_frame.ops), _frame.base));
      final _Snap snap = _undo.removeLast();
      _frame.ops
        ..clear()
        ..addAll(snap.ops);
      _frame.base = snap.base;
      _selection.clear();
    });
  }

  void _redoEdit() {
    if (_redo.isEmpty) return;
    setState(() {
      _undo.add(_Snap(List<DrawOp>.of(_frame.ops), _frame.base));
      final _Snap snap = _redo.removeLast();
      _frame.ops
        ..clear()
        ..addAll(snap.ops);
      _frame.base = snap.base;
      _selection.clear();
    });
  }

  void _copyFrame() {
    _clipboard = List<DrawOp>.of(_frame.ops);
    _toast('Frame copied.');
  }

  void _pasteFrame() {
    final List<DrawOp>? clip = _clipboard;
    if (clip == null || clip.isEmpty) {
      _toast('Copy a frame first.');
      return;
    }
    _pushUndo();
    setState(() {
      _frame.ops.addAll(clip.map((DrawOp op) => op.translated(const Offset(40, 40))));
    });
  }

  void _deleteSelection() {
    if (_selection.isEmpty) return;
    _pushUndo();
    setState(() {
      final List<DrawOp> kept = <DrawOp>[];
      for (int i = 0; i < _frame.ops.length; i++) {
        if (!_selection.contains(i)) kept.add(_frame.ops[i]);
      }
      _frame.ops
        ..clear()
        ..addAll(kept);
      _selection.clear();
    });
  }

  // ---------------------------------------------------------------------------
  // Frames
  // ---------------------------------------------------------------------------

  void _addFrame() {
    _pushUndo();
    setState(() {
      _frames.insert(_index + 1, Frame());
      _index += 1;
      _selection.clear();
    });
  }

  void _duplicateFrame() {
    _pushUndo();
    setState(() {
      _frames.insert(_index + 1, _frame.copy());
      _index += 1;
      _selection.clear();
    });
  }

  void _deleteFrame() {
    if (_frames.length == 1) {
      _clearFrame();
      return;
    }
    _pushUndo();
    setState(() {
      _frames.removeAt(_index);
      if (_index >= _frames.length) _index = _frames.length - 1;
      _selection.clear();
    });
  }

  void _clearFrame() {
    if (_frame.isEmpty) return;
    _pushUndo();
    setState(() {
      _frame.clear();
      _selection.clear();
    });
  }

  // ---------------------------------------------------------------------------
  // Code and export
  // ---------------------------------------------------------------------------

  Future<void> _openCode() async {
    if (_playing) _stop();
    final CodeResult? result = await Navigator.of(context).push<CodeResult>(
      MaterialPageRoute<CodeResult>(builder: (_) => CodeScreen(initialCode: _lastCode)),
    );
    if (result == null || !mounted) return;
    _lastCode = result.code;
    setState(() {
      if (result.append) {
        _frames.addAll(result.frames);
        _index = _frames.length - 1;
      } else {
        _frames
          ..clear()
          ..addAll(result.frames);
        _index = 0;
      }
      _undo.clear();
      _redo.clear();
      _selection.clear();
    });
  }

  /// Two ways to save: a GIF for a short loop, or a real MP4 for a long one.
  void _export() {
    if (_playing) _stop();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SheetTitle('Save the movie'),
              const SizedBox(height: 4),
              Text(
                '${_frames.length} frames · ${_fps} fps · ${_durationLabel()}',
                style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 14),
              _saveChoice(
                icon: Icons.movie_outlined,
                title: 'MP4 video',
                note: 'Best for long animation, up to 5 minutes or more. Plays in the phone gallery.',
                onTap: () {
                  Navigator.of(context).pop();
                  _exportVideo();
                },
              ),
              const SizedBox(height: 10),
              _saveChoice(
                icon: Icons.gif_box_outlined,
                title: 'GIF loop',
                note: 'Small and loops by itself. Best under 30 seconds.',
                onTap: () {
                  Navigator.of(context).pop();
                  _exportGif();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveChoice({
    required IconData icon,
    required String title,
    required String note,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: Palette.cyan, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    note,
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }

  String _durationLabel() {
    final int total = (_frames.length / _fps).round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _exportGif() async {
    if (_playing) _stop();
    if (_busy) return;
    await MediaStore.instance.askAccess();
    setState(() {
      _busy = true;
      _busyLabel = 'Starting...';
      _exportDone = 0;
      _exportTotal = _frames.length;
    });
    try {
      final Uint8List bytes = await GifExporter.encode(
        _frames,
        fps: _fps,
        pixels: math.min(480, widget.project.pixels),
        background: _paper,
        onProgress: (int done, int total) {
          if (!mounted) return;
          setState(() {
            _exportDone = done;
            _exportTotal = total;
            _busyLabel = 'Saving frame $done of $total';
          });
        },
      );
      final String name = 'framecode_${DateTime.now().millisecondsSinceEpoch}.gif';
      SavedMovie? saved;
      try {
        saved = await MediaStore.instance.save(name, bytes);
      } catch (_) {
        saved = null;
      }
      File file;
      if (saved != null) {
        file = saved.file;
      } else {
        final Directory dir = await getTemporaryDirectory();
        file = File('${dir.path}/$name');
        await file.writeAsBytes(bytes);
      }
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Saved to Movies/FrameCode on your phone.');
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'image/gif')],
        text: 'Made with FrameCode',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not make the GIF. $e');
    }
  }

  /// A real MP4. There is no length limit, so five minutes of frames works.
  Future<void> _exportVideo() async {
    if (_playing) _stop();
    if (_busy) return;
    await MediaStore.instance.askAccess();
    final Directory? folder = await MediaStore.instance.folder();
    if (folder == null) {
      _toast('The phone did not let the app save a video.');
      return;
    }
    setState(() {
      _busy = true;
      _busyLabel = 'Drawing frame 1 of ${_frames.length}';
      _exportDone = 0;
      _exportTotal = _frames.length;
    });
    try {
      final String name = 'framecode_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final File? file = await VideoExporter.export(
        frames: _frames,
        fps: _fps,
        folder: folder,
        name: name,
        pixels: 480,
        background: _paper,
        onFrame: (int done, int total) {
          if (!mounted) return;
          setState(() {
            _exportDone = done;
            _exportTotal = total;
            _busyLabel = 'Drawing frame $done of $total';
          });
        },
        onLabel: (String label) {
          if (!mounted) return;
          setState(() {
            _exportDone = 0;
            _exportTotal = 0;
            _busyLabel = label;
          });
        },
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (file == null) {
        _toast('The video could not be made. Try a shorter movie.');
        return;
      }
      await MediaStore.instance.refresh();
      _toast('Saved to Movies/FrameCode on your phone.');
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'video/mp4')],
        text: 'Made with FrameCode',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not make the video. $e');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFF16213C),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.black,
      body: Stack(
        children: <Widget>[
          PageBackground(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: <Widget>[
                  if (!_hide) _topBar(),
                  if (!_hide) _dock(),
                  Expanded(child: _stage()),
                  if (!_hide) _bottomArea(),
                ],
              ),
            ),
          ),
          if (_hide)
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: NeoIconButton(
                    icon: Icons.visibility_outlined,
                    onPressed: () => setState(() => _hide = false),
                    tooltip: 'Show the tools',
                  ),
                ),
              ),
            ),
          if (_busy)
            Positioned(
              top: 78,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    radius: 18,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const _RunningDots(),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _busyLabel,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                            if (_exportTotal > 1) ...<Widget>[
                              const SizedBox(height: 5),
                              SizedBox(
                                width: 150,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: (_exportDone / _exportTotal).clamp(0.0, 1.0),
                                    minHeight: 5,
                                    backgroundColor: Colors.white12,
                                    color: Palette.cyan,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: Row(
        children: <Widget>[
          NeoIconButton(
            icon: Icons.close,
            onPressed: () {
              _stop();
              Navigator.of(context).pop();
            },
            tooltip: 'Close the project',
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => setState(() => _hide = true),
            child: Column(
              children: <Widget>[
                Icon(Icons.crop_free, color: Colors.white.withValues(alpha: 0.85), size: 22),
                const SizedBox(height: 3),
                Text(
                  'HIDE',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          NeoIconButton(
            icon: Icons.ios_share,
            onPressed: _export,
            badgeColor: Palette.pink,
            size: 40,
            tooltip: 'Save as GIF',
          ),
          const SizedBox(width: 8),
          NeoIconButton(icon: Icons.more_vert, onPressed: _menu, size: 40),
        ],
      ),
    );
  }

  Widget _dock() {
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        children: <Widget>[
          _dockTool(Tool.brush, Icons.brush, 'Brush'),
          _dockTool(Tool.eraser, Icons.cleaning_services, 'Eraser'),
          _dockTool(Tool.ruler, Icons.straighten, 'Ruler'),
          _dockTool(Tool.lasso, Icons.gesture, 'Lasso'),
          _dockTool(Tool.bucket, Icons.format_color_fill, 'Bucket'),
          _dockTool(Tool.text, Icons.title, 'Text'),
        ],
      ),
    );
  }

  Widget _dockTool(Tool tool, IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: NeoIconButton(
        icon: icon,
        label: label,
        selected: _tool == tool,
        onPressed: () => setState(() {
          _tool = tool;
          _selection.clear();
        }),
      ),
    );
  }

  Widget _stage() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final Size stage = Size(c.maxWidth, c.maxHeight);
        final Rect paper = _paperRect(stage);
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (PointerDownEvent e) => _pointerDown(e, stage),
                onPointerMove: (PointerMoveEvent e) => _pointerMove(e, stage),
                onPointerUp: (PointerEvent e) => _pointerUp(e, stage),
                onPointerCancel: (PointerEvent e) => _pointerUp(e, stage),
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onDoubleTap: () => setState(() {
                          _zoom = 1;
                          _pan = Offset.zero;
                        }),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: paper,
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            color: _paper,
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                              ),
                              BoxShadow(
                                color: Palette.electric.withValues(alpha: 0.25),
                                blurRadius: 40,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: RepaintBoundary(
                            child: CustomPaint(
                            painter: FramePainter(
                              frame: _frame,
                              previous: _index > 0 ? _frames[_index - 1] : null,
                              live: _live == null
                                  ? null
                                  : StrokeOp(
                                      points: _live!,
                                      color: _tool == Tool.eraser ? Colors.white : _color,
                                      width: _width,
                                      brush: _tool == Tool.eraser ? BrushType.brush : _brush,
                                      alpha: _tool == Tool.eraser ? 1 : _alpha,
                                      erase: _tool == Tool.eraser,
                                    ),
                              showOnion: _onion && !_playing,
                              background: _paper,
                              grid: _grid,
                              lasso: _lasso,
                              guide: _tool == Tool.ruler && _shapeFrom != null && _shapeTo != null
                                  ? (_shapeFrom!, _shapeTo!)
                                  : null,
                              preview: _shapeFrom != null && _shapeTo != null && _makeShape(_shapeFrom!, _shapeTo!) != null
                                  ? _makeShape(_shapeFrom!, _shapeTo!)
                                  : null,
                            ),
                          ),
                          ),
                        ),
                      ),
                    ),
                    if (_softBrush && _live != null && _live!.length > 1)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _BrushAreaPainter(
                              points: _live!,
                              rect: paper,
                              radius: math.max(12, _width * 2.2) / kCanvasSize * paper.width,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (!_hide)
              Positioned(
                right: 8,
                top: 24,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: _rail(),
                ),
              ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Palette.black.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    InkWell(
                      onTap: () => setState(() => _zoom = (_zoom / 1.4).clamp(0.25, 40.0)),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.remove, size: 15, color: Colors.white70),
                      ),
                    ),
                    Text(
                      '${(_zoom * 100).round()}%',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    InkWell(
                      onTap: () => setState(() => _zoom = (_zoom * 1.4).clamp(0.25, 40.0)),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.add, size: 15, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_selection.isNotEmpty)
              Positioned(
                top: 12,
                left: 0,
                right: 0,
                child: Center(child: _selectionBar()),
              ),
          ],
        );
      },
    );
  }

  Widget _selectionBar() {
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '${_selection.length} selected',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 10),
          _miniAction(Icons.delete_outline, 'Delete', _deleteSelection),
          _miniAction(Icons.content_copy, 'Copy', () {
            _clipboard = <DrawOp>[
              for (int i = 0; i < _frame.ops.length; i++)
                if (_selection.contains(i)) _frame.ops[i],
            ];
            _toast('Copied the selection.');
          }),
          _miniAction(Icons.close, 'Done', () => setState(() => _selection.clear())),
        ],
      ),
    );
  }

  Widget _miniAction(IconData icon, String label, VoidCallback onTap) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      style: TextButton.styleFrom(foregroundColor: Colors.white),
    );
  }

  Widget _rail() {
    if (_tool == Tool.lasso) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xF2121E38), Color(0xF2050A18)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < 3; i++)
                Container(
                  width: 3,
                  height: 3,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 3),
                  decoration: const BoxDecoration(color: Colors.white54, shape: BoxShape.circle),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (_tool == Tool.brush)
            _railItem(icon: Icons.format_paint, label: 'BRUSHES', onTap: _openBrushes),
          if (_tool == Tool.ruler)
            _railItem(icon: _rulerShape.icon, label: 'SHAPE', onTap: _openRulerShapes),
          if (_tool == Tool.bucket || _softBrush)
            _railItem(
              icon: _tool == Tool.bucket ? Icons.opacity : Icons.tune,
              label: _tool == Tool.bucket ? 'TIGHTNESS' : 'STRENGTH',
              onTap: _openStrength,
            ),
          _railItem(icon: Icons.circle_outlined, label: 'SIZE', onTap: _openSize),
          if (_tool != Tool.eraser && !_softBrush) _railColor(),
        ],
      ),
    );
  }

  Widget _railItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: <Widget>[
              Icon(icon, size: 22, color: active ? Palette.cyan : Colors.white.withValues(alpha: 0.9)),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 8.2,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: active ? Palette.cyan : Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _railColor() {
    return InkWell(
      onTap: _openColors,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: _color,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: Colors.white54),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: Colors.black.withValues(alpha: 0.5), offset: const Offset(0, 2), blurRadius: 4),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'COLOR',
                style: TextStyle(
                  fontSize: 8.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomArea() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Palette.black.withValues(alpha: 0.75),
            Palette.black,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Timeline(
              frames: _frames,
              index: _index,
              playing: _playing,
              onSelect: (int i) => setState(() {
                _index = i;
                _selection.clear();
              }),
              onAdd: _addFrame,
              onPlay: _togglePlay,
              onPrev: () => setState(() => _index = (_index - 1 + _frames.length) % _frames.length),
              onNext: () => setState(() => _index = (_index + 1) % _frames.length),
              onLongPress: (int i) => _frameMenu(i),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: ActionTile(
                      icon: Icons.music_note,
                      label: 'AUDIO',
                      onTap: () => _toast('Sound comes in a later version.'),
                    ),
                  ),
                  Expanded(
                    child: ActionTile(
                      icon: Icons.undo,
                      label: 'UNDO',
                      onTap: _undo.isEmpty ? null : _undoEdit,
                    ),
                  ),
                  Expanded(
                    child: ActionTile(
                      icon: Icons.redo,
                      label: 'REDO',
                      onTap: _redo.isEmpty ? null : _redoEdit,
                    ),
                  ),
                  Expanded(
                    child: ActionTile(
                      icon: Icons.content_copy,
                      label: 'COPY',
                      onTap: _copyFrame,
                    ),
                  ),
                  Expanded(
                    child: ActionTile(
                      icon: Icons.content_paste,
                      label: 'PASTE',
                      onTap: _pasteFrame,
                    ),
                  ),
                  Expanded(
                    child: ActionTile(
                      icon: Icons.layers_outlined,
                      label: 'LAYER',
                      onTap: _framesSheet,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sheets and menus
  // ---------------------------------------------------------------------------

  Future<void> _openBrushes() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SheetTitle('Brushes'),
                    const SizedBox(height: 4),
                    Text(
                      'Smooth strokes, no cracks. Smudge and Blur change the paint under your finger.',
                      style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6)),
                    ),
                    const SizedBox(height: 10),
                    for (final BrushType type in BrushType.values)
                      InkWell(
                        onTap: () {
                          setState(() => _brush = type);
                          setSheet(() {});
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          height: 62,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: _brush == type
                                ? Palette.electric.withValues(alpha: 0.18)
                                : Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _brush == type ? Palette.cyan : Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              SizedBox(
                                width: 150,
                                height: 40,
                                child: CustomPaint(
                                  painter: _StrokePreviewPainter(
                                    color: _color,
                                    brush: type,
                                    width: _width,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                type.label,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _brush == type ? Icons.check_circle : Icons.chevron_right,
                                size: 18,
                                color: _brush == type ? Palette.cyan : Colors.white38,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openSize() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SheetTitle('Size'),
                    const SizedBox(height: 16),
                    Center(
                      child: Container(
                        width: math.max(10, _width),
                        height: math.max(10, _width),
                        decoration: BoxDecoration(
                          color: _tool == Tool.eraser ? Colors.white : _color,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Palette.cyan.withValues(alpha: 0.4),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Slider(
                      value: _width,
                      min: 2,
                      max: 80,
                      activeColor: Palette.cyan,
                      onChanged: (double v) {
                        setState(() => _width = v);
                        setSheet(() {});
                      },
                    ),
                    Text(
                      '${_width.round()} px',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        for (final double s in <double>[4, 10, 20, 40, 60])
                          ActionChip(
                            label: Text('${s.round()}'),
                            onPressed: () {
                              setState(() => _width = s);
                              setSheet(() {});
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openStrength() async {
    final bool isFill = _tool == Tool.bucket;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SheetTitle(isFill ? 'Fill tightness' : 'Strength'),
                    const SizedBox(height: 6),
                    Text(
                      isFill
                          ? 'How close the colors must be before the bucket spreads.'
                          : 'How much the tool moves the paint under your finger.',
                      style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6)),
                    ),
                    const SizedBox(height: 14),
                    Slider(
                      value: _strength,
                      min: 0.1,
                      max: 0.95,
                      activeColor: Palette.cyan,
                      onChanged: (double v) {
                        setState(() => _strength = v);
                        setSheet(() {});
                      },
                    ),
                    Text('${(_strength * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openRulerShapes() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SheetTitle('Ruler shape'),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a shape, then drag on the canvas to draw it.',
                      style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6)),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        for (final RulerShape shape in RulerShape.values)
                          InkWell(
                            onTap: () {
                              setState(() => _rulerShape = shape);
                              Navigator.of(context).pop();
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 92,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: _rulerShape == shape
                                    ? Palette.electric.withValues(alpha: 0.20)
                                    : Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _rulerShape == shape ? Palette.cyan : Colors.white24,
                                ),
                              ),
                              child: Column(
                                children: <Widget>[
                                  Icon(
                                    shape.icon,
                                    size: 26,
                                    color: _rulerShape == shape ? Palette.cyan : Colors.white,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    shape.label,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openColors() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SheetTitle('Color'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        for (final Color c in _palette)
                          GestureDetector(
                            onTap: () {
                              setState(() => _color = c);
                              setSheet(() {});
                            },
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _color == c ? Palette.cyan : Colors.white24,
                                  width: _color == c ? 3 : 1,
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    offset: const Offset(0, 3),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        const Text('Opacity', style: TextStyle(fontWeight: FontWeight.w700)),
                        Expanded(
                          child: Slider(
                            value: _alpha,
                            min: 0.1,
                            max: 1,
                            activeColor: Palette.cyan,
                            onChanged: (double v) {
                              setState(() => _alpha = v);
                              setSheet(() {});
                            },
                          ),
                        ),
                        Text('${(_alpha * 100).round()}%'),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _frameMenu(int i) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.copy_all, color: Palette.cyan),
              title: const Text('Duplicate frame'),
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _index = i);
                _duplicateFrame();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Palette.pink),
              title: const Text('Delete frame'),
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _index = i);
                _deleteFrame();
              },
            ),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined, color: Colors.white70),
              title: const Text('Clear the frame'),
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _index = i);
                _clearFrame();
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _framesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const SheetTitle('Frames'),
                        const Spacer(),
                        Text(
                          '${_frames.length} · $_fps fps',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 108,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _frames.length,
                        itemBuilder: (BuildContext context, int i) => GestureDetector(
                          onTap: () {
                            setState(() => _index = i);
                            setSheet(() {});
                          },
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: i == _index ? Palette.cyan : Colors.white24,
                                width: i == _index ? 2 : 1,
                              ),
                            ),
                            child: FrameThumb(frame: _frames[i], boxSize: 96, radius: 9),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: NeoButton(
                            onPressed: _addFrame,
                            height: 44,
                            child: const Text('Add frame', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: NeoButton(
                            onPressed: _duplicateFrame,
                            height: 44,
                            gradient: Palette.panel,
                            child: const Text('Duplicate', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        NeoIconButton(icon: Icons.delete_outline, onPressed: _deleteFrame),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _menu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            Widget row(IconData icon, String label, {VoidCallback? onTap, Widget? trailing, String? note}) {
              return ListTile(
                leading: Icon(icon, color: Colors.white.withValues(alpha: 0.85)),
                title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: note == null ? null : Text(note, style: const TextStyle(fontSize: 11.5)),
                trailing: trailing ?? const Icon(Icons.chevron_right, color: Colors.white38),
                onTap: onTap,
              );
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    row(Icons.edit_outlined, 'Project settings', onTap: () {
                      Navigator.of(context).pop();
                      _projectSettings();
                    }),
                    row(Icons.grid_view, 'Frames viewer', onTap: () {
                      Navigator.of(context).pop();
                      _framesSheet();
                    }),
                    row(
                      Icons.layers_outlined,
                      'Onion skin',
                      trailing: NeoSwitch(
                        value: _onion,
                        onChanged: (bool v) {
                          setState(() => _onion = v);
                          setSheet(() {});
                        },
                      ),
                      onTap: () {
                        setState(() => _onion = !_onion);
                        setSheet(() {});
                      },
                    ),
                    row(
                      Icons.grid_4x4,
                      'Grid',
                      trailing: NeoSwitch(
                        value: _grid,
                        onChanged: (bool v) {
                          setState(() => _grid = v);
                          setSheet(() {});
                        },
                      ),
                      onTap: () {
                        setState(() => _grid = !_grid);
                        setSheet(() {});
                      },
                    ),
                    row(Icons.auto_fix_high, 'Magic cut (clear frame)', onTap: () {
                      Navigator.of(context).pop();
                      _clearFrame();
                    }),
                    row(Icons.image_outlined, 'Add image', note: 'Comes in a later version.', onTap: () {
                      Navigator.of(context).pop();
                      _toast('Adding images comes later.');
                    }),
                    row(Icons.videocam_outlined, 'Add video', note: 'Comes in a later version.', onTap: () {
                      Navigator.of(context).pop();
                      _toast('Adding video comes later.');
                    }),
                    row(Icons.code, 'Write code', onTap: () {
                      Navigator.of(context).pop();
                      _openCode();
                    }),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: NeoButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _export();
                        },
                        width: double.infinity,
                        height: 52,
                        radius: 26,
                        gradient: Palette.hot,
                        child: const Text(
                          'MAKE MOVIE',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.6,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _projectSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SheetTitle('Project settings'),
                    const SizedBox(height: 16),
                    _settingRow(
                      'Frames per second',
                      '$_fps FPS',
                      () {
                        const List<int> values = <int>[6, 8, 12, 15, 24];
                        final int next = values[(values.indexOf(_fps) + 1) % values.length];
                        setState(() {
                          _fps = next;
                          widget.project.fps = next;
                        });
                        setSheet(() {});
                      },
                    ),
                    _settingRow(
                      'Canvas size',
                      widget.project.pixels == 1080 ? '1080p' : '720p',
                      () {
                        setState(() {
                          widget.project.pixels = widget.project.pixels == 720 ? 1080 : 720;
                        });
                        setSheet(() {});
                      },
                    ),
                    _settingRow(
                      'Background',
                      _paperName(),
                      () {
                        const List<Color> options = <Color>[
                          Color(0xFFFFFFFF),
                          Color(0xFFF6F1E4),
                          Color(0xFF0B1226),
                        ];
                        final int i = options.indexOf(_paper);
                        final Color next = options[(i + 1) % options.length];
                        setState(() {
                          _paper = next;
                          widget.project.background = next;
                        });
                        setSheet(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${_frames.length} frames · ${widget.project.duration}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _paperName() {
    if (_paper.a < 0.5 || _paper.r < 0.2) return 'Night';
    if (_paper.r > 0.98 && _paper.g > 0.98) return 'White';
    return 'Cream';
  }

  Widget _settingRow(String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.cyan)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20, color: Colors.white54),
          ],
        ),
      ),
    );
  }
}

/// Three dots that run, so the app shows it is still working.
class _RunningDots extends StatefulWidget {
  const _RunningDots();

  @override
  State<_RunningDots> createState() => _RunningDotsState();
}

class _RunningDotsState extends State<_RunningDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext context, Widget? child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < 3; i++)
              Container(
                width: 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Palette.cyan.withValues(
                    alpha: 0.25 + 0.75 * (((_c.value + i * 0.2) % 1.0) < 0.5 ? 0.5 : 0.0),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Shows the area the smudge and blur tools will change.
class _BrushAreaPainter extends CustomPainter {
  const _BrushAreaPainter({required this.points, required this.rect, required this.radius});

  final List<Offset> points;
  final Rect rect;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path();
    for (int i = 0; i < points.length; i++) {
      final Offset p = rect.topLeft + points[i] / kCanvasSize * rect.width;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.cyan.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _BrushAreaPainter old) => true;
}

/// Draws one sample stroke for the brush picker.
class _StrokePreviewPainter extends CustomPainter {
  const _StrokePreviewPainter({required this.color, required this.brush, required this.width});

  final Color color;
  final BrushType brush;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 2 || size.height < 2) return;
    const double unitHeight = 300;
    final double s = size.height / unitHeight;
    final double maxX = size.width / s;
    final List<Offset> pts = <Offset>[];
    for (double x = 0; x <= maxX; x += maxX / 24) {
      pts.add(Offset(x, unitHeight / 2 + math.sin((x / maxX) * math.pi * 2) * 55));
    }
    canvas.save();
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StrokePreviewPainter old) => true;
}
