import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../models/frame.dart';
import 'renderer.dart';

/// Builds one animated GIF from the frames.
class GifExporter {
  GifExporter._();

  static Future<Uint8List> encode(
    List<Frame> frames, {
    required int fps,
    int pixels = 720,
    ui.Color background = const ui.Color(0xFFFFFFFF),
  }) async {
    if (frames.isEmpty) throw StateError('There are no frames to save.');
    final int delay = math.max(2, (100 / math.max(1, fps)).round());
    final img.GifEncoder encoder = img.GifEncoder(repeat: 0);
    for (final Frame frame in frames) {
      final ui.Image image = await renderFrameImage(frame, pixels, background: background);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) continue;
      final img.Image? decoded = img.decodePng(data.buffer.asUint8List());
      if (decoded == null) continue;
      encoder.addFrame(decoded, duration: delay);
    }
    final Uint8List? bytes = encoder.finish();
    if (bytes == null) throw StateError('The GIF encoder failed.');
    return bytes;
  }
}
