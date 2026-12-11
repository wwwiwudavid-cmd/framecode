import 'package:flutter/material.dart';

import '../engine/script_engine.dart';
import '../models/frame.dart';
import '../samples.dart';
import '../ui/kit.dart';

/// What the code screen gives back to the editor.
class CodeResult {
  const CodeResult(this.code, this.frames, {this.append = false});

  final String code;
  final List<Frame> frames;
  final bool append;
}

class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  late final TextEditingController _controller;
  String? _error;
  bool _append = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialCode ?? stickmanWalk);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _run() {
    FocusScope.of(context).unfocus();
    try {
      final List<Frame> frames = ScriptEngine.run(_controller.text);
      if (frames.isEmpty) {
        setState(() => _error = 'The script made no frames. Add a drawing command.');
        return;
      }
      Navigator.of(context).pop(CodeResult(_controller.text, frames, append: _append));
    } on ScriptError catch (e) {
      setState(() => _error = e.toString());
    } catch (e) {
      setState(() => _error = 'Something went wrong: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.black,
      body: PageBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 12, 2),
                child: Row(
                  children: <Widget>[
                    NeoIconButton(
                      icon: Icons.arrow_back,
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Back to the drawing',
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Code',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    NeoIconButton(icon: Icons.help_outline, onPressed: _showHelp, size: 40),
                    const SizedBox(width: 8),
                    NeoButton(
                      onPressed: _run,
                      height: 42,
                      radius: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.play_arrow, size: 18, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Run',
                            style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Color(0xFF101B33), Color(0xFF070D1B)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _controller,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    cursorColor: Palette.cyan,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 14,
                      height: 1.5,
                      color: Color(0xFFE8F0FF),
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(14),
                      hintText: 'circle 500 500 100',
                      hintStyle: TextStyle(color: Colors.white24),
                    ),
                  ),
                ),
              ),
              if (_error != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Palette.pink.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Palette.pink.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(Icons.error_outline, size: 18, color: Palette.pink),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(fontSize: 13, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  children: <Widget>[
                    for (final Sample s in samples)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(s.name, style: const TextStyle(fontSize: 12)),
                          backgroundColor: const Color(0xFF152039),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                          onPressed: () => setState(() {
                            _controller.text = s.code;
                            _error = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: SwitchListTile(
                  dense: true,
                  value: _append,
                  activeThumbColor: Palette.cyan,
                  onChanged: (bool v) => setState(() => _append = v),
                  title: const Text('Add to the end of the timeline', style: TextStyle(fontSize: 14)),
                  subtitle: Text(
                    'Off: the code replaces the frames you drew.',
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.5)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHelp() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A1224),
      builder: (BuildContext context) {
        final TextStyle mono = TextStyle(
          fontFamily: 'monospace',
          fontSize: 13,
          color: Theme.of(context).colorScheme.primary,
        );
        // Code on its own line keeps the list short and easy to read on a
        // small phone screen.
        Widget row(String code, String text) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(code, style: mono),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(fontSize: 13)),
              ],
            ),
          );
        }

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          builder: (BuildContext context, ScrollController controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: <Widget>[
                Text('Commands', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                const Text(
                  'The canvas is 1000 by 1000. x goes right, y goes down. '
                  'Angles are in degrees. One frame per "frame" line.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 14),
                Text(
                  'First script',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                row('color #101820\nwidth 10\ncircle 500 500 200\nframe',
                    'Ink color, line width, one circle, then the end of the frame.'),
                row('frame', 'Closes the current picture. Add more frames to animate.'),
                row('for i = 0 to 23 {\n  ...\n  frame\n}',
                    'A loop. Each pass makes one frame, so the picture moves by itself.'),
                const SizedBox(height: 10),
                Text('All commands', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                row('circle x y r', 'Circle outline.'),
                row('dot x y r', 'Filled circle.'),
                row('line x1 y1 x2 y2', 'Straight line.'),
                row('rect x y w h', 'Rectangle outline.'),
                row('fillrect x y w h', 'Filled rectangle.'),
                row('poly x1 y1 x2 y2 ...', 'Shape through the points.'),
                row('text x y "Hello" size', 'Text. Size is optional.'),
                row('color red', 'Color by name or #ff8800.'),
                row('width 8', 'Line width.'),
                row('clear', 'Erase the frame you are drawing.'),
                row('frame', 'End this frame and start the next.'),
                row('hold 3', 'Repeat the last frame 3 times.'),
                row('let x = 10', 'Make a number you can use later.'),
                row('repeat 5 { ... }', 'Do the block 5 times.'),
                row('for i = 0 to 23 { ... }', 'Loop with a counter. Add step 2 to skip.'),
                const SizedBox(height: 8),
                Text('Math', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                row('+ - * / ( )', 'Numbers and brackets.'),
                row('sin cos tan', 'Angles in degrees.'),
                row('abs floor round sqrt', 'Rounding and roots.'),
                row('min max random', 'Small helpers.'),
                const SizedBox(height: 8),
                const Text(
                  'Tip: put "frame" inside a loop. Each loop pass becomes one frame, '
                  'so the animation plays by itself.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
