import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/frame.dart';

/// Paints one frame into a canvas of [size] pixels.
void paintFrame(Canvas canvas, Frame frame, Size size, {double opacity = 1.0}) {
  if (opacity >= 1.0) {
    for (final DrawOp op in frame.ops) {
      op.paint(canvas, size);
    }
    return;
  }
  canvas.saveLayer(
    Offset.zero & size,
    Paint()..color = Color.fromARGB((255 * opacity).round().clamp(0, 255), 255, 255, 255),
  );
  for (final DrawOp op in frame.ops) {
    op.paint(canvas, size);
  }
  canvas.restore();
}

/// Renders a frame to an image. Used by the GIF exporter.
Future<ui.Image> renderFrameImage(
  Frame frame,
  int pixels, {
  Color background = const Color(0xFFFFFFFF),
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final Size size = Size(pixels.toDouble(), pixels.toDouble());
  canvas.drawRect(Offset.zero & size, Paint()..color = background);
  paintFrame(canvas, frame, size);
  final ui.Picture picture = recorder.endRecording();
  return picture.toImage(pixels, pixels);
}
