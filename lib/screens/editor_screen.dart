import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/exporter.dart';
import '../models/frame.dart';
import '../widgets/canvas_view.dart';
import '../widgets/timeline.dart';
import 'code_screen.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.initialFrames, this.initialFps = 12});

  final List<Frame>? initialFrames;
  final int initialFps;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  static const List<Color> _palette = <Color>[
    Color(0xFF1B1B1B),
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
  ];

  late List<Frame> _frames;
  late int _fps;
  int _index = 0;
  Color _color = const Color(0xFF1B1B1B);
  double _width = 8;
  bool _eraser = false;
  bool _onion = true;
  bool _playing = false;
  bool _busy = false;
  Timer? _timer;
  List<Offset>? _live;
  final List<List<DrawOp>> _undo = <List<DrawOp>>[];
  String? _lastCode;

  Frame get _frame => _frames[_index];

  @override
  void initState() {
    super.initState();
    _fps = widget.initialFps;
    final List<Frame>? given = widget.initialFrames;
    _frames = (given == null || given.isEmpty) ? <Frame>[Frame()] : List<Frame>.of(given);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Playback
  // -------------------------------------------------------------------------

  void _togglePlay() {
    if (_playing) {
      _stop();
    } else {
      _start();
    }
  }

  void _start() {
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

  // -------------------------------------------------------------------------
  // Drawing
  // -------------------------------------------------------------------------

  Offset _toCanvas(Offset local, Size size) {
    return Offset(
      local.dx / size.width * kCanvasSize,
      local.dy / size.height * kCanvasSize,
    );
  }

  void _pushUndo() {
    _undo.add(List<DrawOp>.of(_frame.ops));
    if (_undo.length > 50) _undo.removeAt(0);
  }

  void _beginStroke(Offset local, Size size) {
    if (_playing) _stop();
    _pushUndo();
    setState(() => _live = <Offset>[_toCanvas(local, size)]);
  }

  void _extendStroke(Offset local, Size size) {
    if (_live == null) return;
    setState(() => _live!.add(_toCanvas(local, size)));
  }

  void _endStroke() {
    final List<Offset>? points = _live;
    if (points == null || points.isEmpty) {
      setState(() => _live = null);
      return;
    }
    setState(() {
      _frame.ops.add(StrokeOp(
        points: List<Offset>.of(points),
        color: _eraser ? Colors.white : _color,
        width: _width,
      ));
      _live = null;
    });
  }

  void _dot(Offset local, Size size) {
    if (_playing) _stop();
    _pushUndo();
    setState(() {
      _frame.ops.add(StrokeOp(
        points: <Offset>[_toCanvas(local, size)],
        color: _eraser ? Colors.white : _color,
        width: _width,
      ));
    });
  }

  void _undoStroke() {
    if (_undo.isEmpty) return;
    setState(() {
      final List<DrawOp> previous = _undo.removeLast();
      _frame.ops
        ..clear()
        ..addAll(previous);
    });
  }

  void _clearFrame() {
    if (_frame.ops.isEmpty) return;
    _pushUndo();
    setState(() => _frame.ops.clear());
  }

  // -------------------------------------------------------------------------
  // Frames
  // -------------------------------------------------------------------------

  void _addFrame() {
    setState(() {
      _frames.insert(_index + 1, Frame());
      _index += 1;
      _undo.clear();
    });
  }

  void _duplicateFrame() {
    setState(() {
      _frames.insert(_index + 1, _frame.copy());
      _index += 1;
      _undo.clear();
    });
  }

  void _deleteFrame() {
    if (_frames.length == 1) {
      _clearFrame();
      return;
    }
    setState(() {
      _frames.removeAt(_index);
      if (_index >= _frames.length) _index = _frames.length - 1;
      _undo.clear();
    });
  }

  // -------------------------------------------------------------------------
  // Code and export
  // -------------------------------------------------------------------------

  Future<void> _openCode() async {
    if (_playing) _stop();
    final CodeResult? result = await Navigator.of(context).push<CodeResult>(
      MaterialPageRoute<CodeResult>(builder: (_) => CodeScreen(initialCode: _lastCode)),
    );
    if (result == null || !mounted) return;
    setState(() {
      _lastCode = result.code;
      if (result.append) {
        _index = _frames.length;
        _frames.addAll(result.frames);
      } else {
        _frames = List<Frame>.of(result.frames);
        _index = 0;
      }
      _undo.clear();
    });
  }

  Future<void> _export() async {
    if (_playing) _stop();
    if (_busy) return;
    setState(() => _busy = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Building the GIF...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final Uint8List bytes = await GifExporter.encode(_frames, fps: _fps);
      final Directory dir = await getTemporaryDirectory();
      final File file = File(
        '${dir.path}/framecode_${DateTime.now().millisecondsSinceEpoch}.gif',
      );
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() => _busy = false);
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'image/gif')],
        text: 'Made with FrameCode',
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not make the GIF: $e')),
      );
    }
  }

  // -------------------------------------------------------------------------
  // UI
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('FrameCode', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: <Widget>[
          IconButton(
            tooltip: 'Onion skin',
            isSelected: _onion,
            icon: const Icon(Icons.layers_outlined),
            selectedIcon: const Icon(Icons.layers),
            onPressed: () => setState(() => _onion = !_onion),
          ),
          IconButton(
            tooltip: _playing ? 'Pause' : 'Play',
            icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
            onPressed: _togglePlay,
          ),
          PopupMenuButton<int>(
            tooltip: 'Speed',
            initialValue: _fps,
            onSelected: (int value) {
              setState(() => _fps = value);
              if (_playing) {
                _start();
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<int>>[
              for (final int f in <int>[6, 8, 12, 15, 24])
                PopupMenuItem<int>(value: f, child: Text('$f frames per second')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(child: Text('$_fps fps')),
            ),
          ),
          IconButton(
            tooltip: 'Write code',
            icon: const Icon(Icons.code),
            onPressed: _openCode,
          ),
          IconButton(
            tooltip: 'Save as GIF',
            icon: const Icon(Icons.movie_creation_outlined),
            onPressed: _busy ? null : _export,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final Size size = Size(constraints.maxWidth, constraints.maxHeight);
                      return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: GestureDetector(
                            onTapDown: (TapDownDetails d) => _dot(d.localPosition, size),
                            onPanStart: (DragStartDetails d) => _beginStroke(d.localPosition, size),
                            onPanUpdate: (DragUpdateDetails d) => _extendStroke(d.localPosition, size),
                            onPanEnd: (_) => _endStroke(),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                CustomPaint(
                                  painter: FramePainter(
                                    frame: _frame,
                                    previous: _index > 0 ? _frames[_index - 1] : null,
                                    live: _live,
                                    liveColor: _eraser ? Colors.white : _color,
                                    liveWidth: _width,
                                    showOnion: _onion && !_playing,
                                  ),
                                ),
                                if (_frame.ops.isEmpty && _live == null && !_playing)
                                  IgnorePointer(
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(24),
                                        child: Text(
                                          'Draw here.\nOr tap </> to write code that draws every frame.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.black.withValues(alpha: 0.35),
                                            fontSize: 14,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          Timeline(
            frames: _frames,
            index: _index,
            onSelect: (int i) => setState(() {
              _index = i;
              _undo.clear();
            }),
            onAdd: _addFrame,
            onDuplicate: _duplicateFrame,
            onDelete: _deleteFrame,
          ),
          _toolbar(theme),
        ],
      ),
    );
  }

  Widget _toolbar(ThemeData theme) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.5))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: <Widget>[
                  for (final Color c in _palette) _swatch(theme, c),
                ],
              ),
            ),
            Row(
              children: <Widget>[
                Icon(Icons.brush, size: 18, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                Expanded(
                  child: Slider(
                    value: _width,
                    min: 1,
                    max: 40,
                    onChanged: (double v) => setState(() => _width = v),
                  ),
                ),
                IconButton(
                  tooltip: 'Eraser',
                  isSelected: _eraser,
                  icon: const Icon(Icons.auto_fix_normal),
                  selectedIcon: const Icon(Icons.auto_fix_high),
                  onPressed: () => setState(() => _eraser = !_eraser),
                ),
                IconButton(
                  tooltip: 'Undo',
                  icon: const Icon(Icons.undo),
                  onPressed: _undoStroke,
                ),
                IconButton(
                  tooltip: 'Clear frame',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: _clearFrame,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _swatch(ThemeData theme, Color c) {
    final bool selected = _color == c && !_eraser;
    return GestureDetector(
      onTap: () => setState(() {
        _color = c;
        _eraser = false;
      }),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? theme.colorScheme.primary : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}
