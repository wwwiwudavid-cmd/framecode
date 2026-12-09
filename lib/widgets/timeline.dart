import 'package:flutter/material.dart';

import '../models/frame.dart';
import '../ui/kit.dart';
import 'canvas_view.dart';

/// The strip of frames under the canvas.
class Timeline extends StatelessWidget {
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
              scrollDirection: Axis.horizontal,
              itemCount: frames.length + 1,
              padding: const EdgeInsets.symmetric(vertical: 14),
              itemBuilder: (BuildContext context, int i) {
                if (i == frames.length) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: onAdd,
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
                final bool selected = i == index;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => onSelect(i),
                    onLongPress: onLongPress == null ? null : () => onLongPress!(i),
                    child: Container(
                      width: 84,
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
                          FrameThumb(frame: frames[i], boxSize: 78, radius: 10),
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            color: Colors.white.withValues(alpha: 0.8),
            onPressed: onPrev,
            icon: const Icon(Icons.skip_previous),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 26,
            color: Colors.white,
            onPressed: onPlay,
            icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 20,
            color: Colors.white.withValues(alpha: 0.8),
            onPressed: onNext,
            icon: const Icon(Icons.skip_next),
          ),
        ],
      ),
    );
  }
}
