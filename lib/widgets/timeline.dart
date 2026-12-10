import 'package:flutter/material.dart';

import '../models/frame.dart';
import '../ui/kit.dart';
import 'canvas_view.dart';

/// The strip of frames under the canvas. The strip stays still while the
/// animation plays, so your eye can follow the moving picture on top.
class Timeline extends StatefulWidget {
  const Timeline({
    super.key,
    required this.frames,
    required this.index,
    required this.onSelect,
    required this.onAdd,
    this.playing = false,
    this.onPlay,
    this.onPrev,
    this.onNext,
    this.onLongPress,
  });

  final List<Frame> frames;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final bool playing;
  final VoidCallback? onPlay;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final void Function(int index)? onLongPress;

  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  static const double _itemWidth = 92;
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant Timeline old) {
    super.didUpdateWidget(old);
    if (!widget.playing && old.index != widget.index) {
      _showSelected();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Moves the strip only when the user picks a frame by hand.
  void _showSelected() {
    if (!_scroll.hasClients) return;
    final double target = (widget.index * _itemWidth - 70).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: Row(
        children: <Widget>[
          const SizedBox(width: 10),
          _transport(),
          const SizedBox(width: 10),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              itemCount: widget.frames.length + 1,
              padding: const EdgeInsets.symmetric(vertical: 14),
              itemBuilder: (BuildContext context, int i) {
                if (i == widget.frames.length) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: widget.onAdd,
                      child: Container(
                        width: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.4,
                          ),
                          color: Colors.white.withValues(alpha: 0.04),
                        ),
                        child: const Icon(Icons.add, color: Colors.white70, size: 26),
                      ),
                    ),
                  );
                }
                final bool selected = i == widget.index;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => widget.onSelect(i),
                    onLongPress:
                        widget.onLongPress == null ? null : () => widget.onLongPress!(i),
                    child: SizedBox(
                      width: 84,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          gradient: selected ? Palette.accent : null,
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: selected
                              ? <BoxShadow>[
                                  BoxShadow(
                                    color: Palette.electric.withValues(alpha: 0.5),
                                    blurRadius: 14,
                                  ),
                                ]
                              : null,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: selected ? 0.6 : 0.18),
                          ),
                        ),
                        child: Stack(
                          children: <Widget>[
                            FrameThumb(frame: widget.frames[i], boxSize: 78, radius: 10),
                            if (widget.playing && selected)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: 0,
                                child: Container(
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: Palette.cyan,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            Positioned(
                              right: 4,
                              bottom: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Palette.pink,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _transport() {
    return GlassPanel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _button(Icons.skip_previous, widget.onPrev, 38),
          _button(
            widget.playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
            widget.onPlay,
            46,
          ),
          _button(Icons.skip_next, widget.onNext, 38),
        ],
      ),
    );
  }

  Widget _button(IconData icon, VoidCallback? onTap, double size) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: 56,
        child: Icon(
          icon,
          size: size * 0.62,
          color: Colors.white.withValues(alpha: onTap == null ? 0.35 : 0.9),
        ),
      ),
    );
  }
}
