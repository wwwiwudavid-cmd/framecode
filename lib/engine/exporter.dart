import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../models/frame.dart';
import 'renderer.dart';

/// Builds one animated GIF from the frames, fast.
class GifExporter {
  GifExporter._();

  static Future<Uint8List> encode(
    List<Frame> frames, {
    required int fps,
    int pixels = 480,
    ui.Color background = const ui.Color(0xFFFFFFFF),
    void Function(int done, int total)? onProgress,
  }) async {
    if (frames.isEmpty) throw StateError('There are no frames to save.');
    final int delay = math.max(2, (100 / math.max(1, fps)).round());
    // Fewer colors, no dither and a wide pixel sample make each frame much
    // faster to pack. The result still looks clean on a phone screen.
    final img.GifEncoder encoder = img.GifEncoder(
      repeat: 0,
      numColors: 128,
      samplingFactor: 20,
      dither: img.DitherKernel.none,
    );
    final int total = frames.length;
    for (int i = 0; i < total; i++) {
      final ui.Image image = await renderFrameImage(
        frames[i],
        pixels,
        background: background,
      );
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (data == null) continue;
      final img.Image raw = img.Image.fromBytes(
        width: pixels,
        height: pixels,
        bytes: data.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      encoder.addFrame(raw, duration: delay);
      onProgress?.call(i + 1, total);
    }
    final Uint8List? bytes = encoder.finish();
    if (bytes == null) throw StateError('The GIF encoder failed.');
    return bytes;
  }
}
