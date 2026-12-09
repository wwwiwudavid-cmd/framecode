import 'package:flutter/material.dart';

import '../engine/script_engine.dart';
import '../models/frame.dart';
import '../samples.dart';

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
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Code'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Commands',
            icon: const Icon(Icons.help_outline),
            onPressed: _showHelp,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: _run,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Run'),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  height: 1.5,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(14),
                  hintText: 'circle 500 500 100',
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
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.error_outline, size: 18, color: theme.colorScheme.onErrorContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.onErrorContainer, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: <Widget>[
                  for (final Sample s in samples)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(s.name),
                        onPressed: () => setState(() {
                          _controller.text = s.code;
                          _error = null;
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: SwitchListTile(
              dense: true,
              value: _append,
              onChanged: (bool v) => setState(() => _append = v),
              title: const Text('Add to the end of the timeline'),
              subtitle: const Text('Off: the code replaces the frames you drew.'),
            ),
          ),
        ],
      ),
    );
  }

  void _showHelp() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext context) {
        final TextStyle mono = TextStyle(
          fontFamily: 'monospace',
          fontSize: 13,
          color: Theme.of(context).colorScheme.primary,
        );
        Widget row(String code, String text) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: 190, child: Text(code, style: mono)),
                Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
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
                const SizedBox(height: 16),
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
