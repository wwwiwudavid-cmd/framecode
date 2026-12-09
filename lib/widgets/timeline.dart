import 'package:flutter/material.dart';

import '../models/frame.dart';
import 'canvas_view.dart';

/// The strip of frames under the canvas.
class Timeline extends StatelessWidget {
  const Timeline({
    super.key,
    required this.frames,
    required this.index,
    required this.onSelect,
    required this.onAdd,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<Frame> frames;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      height: 92,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.4))),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: frames.length,
              itemBuilder: (BuildContext context, int i) {
                final bool selected = i == index;
                return GestureDetector(
                  onTap: () => onSelect(i),
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? theme.colorScheme.primary : theme.dividerColor,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    child: Stack(
                      children: <Widget>[
                        FrameThumb(frame: frames[i], size: 60),
                        Positioned(
                          right: 2,
                          bottom: 0,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          IconButton(
            tooltip: 'Add frame',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: onAdd,
          ),
          IconButton(
            tooltip: 'Duplicate frame',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: onDuplicate,
          ),
          IconButton(
            tooltip: 'Delete frame',
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
