from pathlib import Path


def edit(path, pairs):
    p = Path(path)
    s = p.read_text(encoding='utf-8')
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit(f'{path}: expected 1 match, got {n} for:\n{old[:120]}')
        s = s.replace(old, new)
    p.write_text(s, encoding='utf-8')


E = 'lib/screens/editor_screen.dart'

OLD = """  Future<void> _export() async {
    if (_playing) _stop();
    if (_busy) return;
    await MediaStore.instance.askAccess();"""

NEW = """  /// Two ways to save: a GIF for a short loop, or a real MP4 for a long one.
  void _export() {
    if (_playing) _stop();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0A1224),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SheetTitle('Save the movie'),
              const SizedBox(height: 4),
              Text(
                '${_frames.length} frames · ${_fps} fps · ${_durationLabel()}',
                style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 14),
              _saveChoice(
                icon: Icons.movie_outlined,
                title: 'MP4 video',
                note: 'Best for long animation, up to 5 minutes or more. Plays in the phone gallery.',
                onTap: () {
                  Navigator.of(context).pop();
                  _exportVideo();
                },
              ),
              const SizedBox(height: 10),
              _saveChoice(
                icon: Icons.gif_box_outlined,
                title: 'GIF loop',
                note: 'Small and loops by itself. Best under 30 seconds.',
                onTap: () {
                  Navigator.of(context).pop();
                  _exportGif();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveChoice({
    required IconData icon,
    required String title,
    required String note,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: Palette.cyan, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    note,
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }

  String _durationLabel() {
    final int total = (_frames.length / _fps).round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _exportGif() async {
    if (_playing) _stop();
    if (_busy) return;
    await MediaStore.instance.askAccess();"""

TAIL_OLD = """      _toast('Could not make the GIF. $e');
    }
  }
"""

TAIL_NEW = """      _toast('Could not make the GIF. $e');
    }
  }

  /// A real MP4. There is no length limit, so five minutes of frames works.
  Future<void> _exportVideo() async {
    if (_playing) _stop();
    if (_busy) return;
    await MediaStore.instance.askAccess();
    final Directory? folder = await MediaStore.instance.folder();
    if (folder == null) {
      _toast('The phone did not let the app save a video.');
      return;
    }
    setState(() {
      _busy = true;
      _busyLabel = 'Drawing frame 1 of ${_frames.length}';
      _exportDone = 0;
      _exportTotal = _frames.length;
    });
    try {
      final String name = 'framecode_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final File? file = await VideoExporter.export(
        frames: _frames,
        fps: _fps,
        folder: folder,
        name: name,
        pixels: 480,
        background: _paper,
        onFrame: (int done, int total) {
          if (!mounted) return;
          setState(() {
            _exportDone = done;
            _exportTotal = total;
            _busyLabel = 'Drawing frame $done of $total';
          });
        },
        onLabel: (String label) {
          if (!mounted) return;
          setState(() {
            _exportDone = 0;
            _exportTotal = 0;
            _busyLabel = label;
          });
        },
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (file == null) {
        _toast('The video could not be made. Try a shorter movie.');
        return;
      }
      await MediaStore.instance.refresh();
      _toast('Saved to Movies/FrameCode on your phone.');
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'video/mp4')],
        text: 'Made with FrameCode',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not make the video. $e');
    }
  }
"""

edit(E, [(OLD, NEW), (TAIL_OLD, TAIL_NEW)])
print('PATCH 6 OK')
