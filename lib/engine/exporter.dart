import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../models/frame.dart';
import 'renderer.dart';

/// Turns the timeline into an animated GIF.
class GifExporter {
  static Future<Uint8List> encode(
    List<Frame> frames, {
    required int fps,
    int pixels = 720,
  }) async {
    if (frames.isEmpty) {
      throw StateError('There are no frames to save.');
    }
    final int delay = (1000 / fps).round().clamp(20, 1000);
    final img.GifEncoder encoder = img.GifEncoder(repeat: 0);

    for (final Frame frame in frames) {
      final ui.Image image = await renderFrameImage(frame, pixels);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) continue;
      final img.Image? decoded = img.decodePng(data.buffer.asUint8List());
      if (decoded == null) continue;
      encoder.addFrame(decoded, duration: delay);
    }

    final Uint8List? bytes = encoder.finish();
    if (bytes == null) {
      throw StateError('The GIF could not be built.');
    }
    return bytes;
  }
}
