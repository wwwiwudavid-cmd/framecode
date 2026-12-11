from pathlib import Path

BODY = """import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';

import '../models/frame.dart';
import 'renderer.dart';

/// Makes a real MP4 video from the frames.
///
/// A GIF cannot hold five minutes, so for long animations every frame goes to
/// a temporary PNG and ffmpeg packs them into one MP4 file.
class VideoExporter {
  VideoExporter._();

  static Future<File?> export({
    required List<Frame> frames,
    required int fps,
    required Directory folder,
    required String name,
    int pixels = 480,
    ui.Color background = const ui.Color(0xFFFFFFFF),
    void Function(int done, int total)? onFrame,
    void Function(String label)? onLabel,
  }) async {
    if (frames.isEmpty) return null;
    final Directory work = Directory(
      '${folder.path}/.frames_${DateTime.now().millisecondsSinceEpoch}',
    );
    await work.create(recursive: true);
    final String out = '${folder.path}/$name';
    try {
      for (int i = 0; i < frames.length; i++) {
        final ui.Image image = await renderFrameImage(
          frames[i],
          pixels,
          background: background,
        );
        final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (data == null) continue;
        final File file = File('${work.path}/${i.toString().padLeft(5, '0')}.png');
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        onFrame?.call(i + 1, frames.length);
      }
      onLabel?.call('Making the video...');
      final int speed = fps.clamp(2, 60);
      // mpeg4 is built into every ffmpeg build and plays on Android without
      // extra codecs, so the app stays small.
      final String command =
          '-y -framerate $speed -i "${work.path}/%05d.png" '
          '-c:v mpeg4 -q:v 4 -pix_fmt yuv420p -movflags +faststart "$out"';
      final session = await FFmpegKit.execute(command);
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code)) return null;
      return File(out);
    } catch (_) {
      return null;
    } finally {
      try {
        if (await work.exists()) await work.delete(recursive: true);
      } catch (_) {
        // A leftover temp folder is harmless.
      }
    }
  }
}
"""

Path('lib/engine/video_export.dart').write_text(BODY, encoding='utf-8')
print('PATCH 8 OK')
