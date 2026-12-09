import 'package:flutter/material.dart';

import '../engine/renderer.dart';
import '../models/frame.dart';

/// Shows one frame, with an optional ghost of the frame before it.
class FramePainter extends CustomPainter {
  FramePainter({
    required this.frame,
    this.previous,
    this.live,
    this.liveColor = const Color(0xFF1B1B1B),
    this.liveWidth = 8,
    this.showOnion = true,
    this.background = const Color(0xFFFFFFFF),
  });

  final Frame frame;
  final Frame? previous;
  final List<Offset>? live;
  final Color liveColor;
  final double liveWidth;
  final bool showOnion;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    if (showOnion && previous != null && previous!.ops.isNotEmpty) {
      paintFrame(canvas, previous!, size, opacity: 0.20);
    }
    paintFrame(canvas, frame, size);
    if (live != null && live!.isNotEmpty) {
      StrokeOp(points: live!, color: liveColor, width: liveWidth).paint(canvas, size);
    }
  }

  @override
  bool shouldRepaint(covariant FramePainter oldDelegate) => true;
}

/// A small square preview of a frame, used in the timeline.
class FrameThumb extends StatelessWidget {
  const FrameThumb({super.key, required this.frame, this.size = 64});

  final Frame frame;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: FramePainter(frame: frame, showOnion: false),
    );
  }
}
