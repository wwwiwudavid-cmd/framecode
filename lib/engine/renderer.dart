import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/frame.dart';

/// Paints one frame into a canvas of [size] pixels.
void paintFrame(Canvas canvas, Frame frame, Size size, {double opacity = 1.0}) {
  final bool erase = frame.ops.any((DrawOp op) => op is StrokeOp && op.erase);
  final bool layer = opacity < 1.0 || erase;
  if (layer) {
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
    );
  }
  final ui.Image? base = frame.base;
  if (base != null) {
    canvas.drawImageRect(
      base,
      Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
  for (final DrawOp op in frame.ops) {
    op.paint(canvas, size);
  }
  if (layer) canvas.restore();
}

/// Paints a frame with one stroke on top that is not saved yet.
void paintFrameWithLive(Canvas canvas, Frame frame, Size size, StrokeOp? live) {
  final bool erase = (live?.erase ?? false) || frame.ops.any((DrawOp op) => op is StrokeOp && op.erase);
  if (erase) canvas.saveLayer(Offset.zero & size, Paint());
  final ui.Image? base = frame.base;
  if (base != null) {
    canvas.drawImageRect(
      base,
      Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
  for (final DrawOp op in frame.ops) {
    op.paint(canvas, size);
  }
  live?.paint(canvas, size);
  if (erase) canvas.restore();
}

/// Renders a frame to an image. Used by the GIF exporter and the raster tools.
Future<ui.Image> renderFrameImage(
  Frame frame,
  int pixels, {
  Color background = const Color(0xFFFFFFFF),
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  final Size size = Size(pixels.toDouble(), pixels.toDouble());
  if (background.a > 0) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
  }
  paintFrame(canvas, frame, size);
  final ui.Picture picture = recorder.endRecording();
  return picture.toImage(pixels, pixels);
}
