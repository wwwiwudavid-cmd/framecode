import 'package:flutter/material.dart';

import '../models/frame.dart';
import '../models/project.dart';
import '../ui/kit.dart';

/// The sheet that asks for a name, a background and a format.
class CreateProjectSheet extends StatefulWidget {
  const CreateProjectSheet({super.key});

  @override
  State<CreateProjectSheet> createState() => _CreateProjectSheetState();
}

class _CreateProjectSheetState extends State<CreateProjectSheet> {
  final TextEditingController _name = TextEditingController();
  Color _background = const Color(0xFFFFFFFF);
  int _pixels = 720;
  int _fps = 12;

  static const List<Color> _backgrounds = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFF6F1E4),
    Color(0xFF0B1226),
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    final String name = _name.text.trim();
    Navigator.of(context).pop(
      Project(
        name: name.isEmpty ? 'Untitled' : name,
        frames: <Frame>[Frame()],
        fps: _fps,
        background: _background,
        pixels: _pixels,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                NeoIconButton(
                  icon: Icons.close,
                  size: 40,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                Text(
                  'New project',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 40),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'PROJECT NAME',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: Palette.cyan,
              ),
            ),
            TextField(
              controller: _name,
              autofocus: false,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: 'Name your animation',
                hintStyle: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.white.withValues(alpha: 0.28),
                ),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                ),
                focusedBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: Palette.cyan, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'CHOOSE BACKGROUND',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: Palette.cyan,
              ),
            ),
            const SizedBox(height: 10),
            GlassPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                children: <Widget>[
                  Container(
                    height: 84,
                    decoration: BoxDecoration(
                      color: _background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (final Color c in _backgrounds)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _background = c),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _background == c ? Palette.cyan : Colors.white24,
                                  width: _background == c ? 3 : 1,
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'FORMAT',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: Palette.cyan,
              ),
            ),
            const SizedBox(height: 8),
            _picker(
              'Canvas size',
              _pixels == 1080 ? 'Full HD (1080p)' : 'YouTube (720p)',
              onTap: () => setState(() => _pixels = _pixels == 720 ? 1080 : 720),
            ),
            const SizedBox(height: 14),
            _picker(
              'Frames per second',
              '$_fps FPS',
              onTap: () {
                const List<int> values = <int>[6, 8, 12, 15, 24];
                final int next = values[(values.indexOf(_fps) + 1) % values.length];
                setState(() => _fps = next);
              },
            ),
            const SizedBox(height: 18),
            NeoButton(
              onPressed: _create,
              width: double.infinity,
              height: 54,
              gradient: Palette.hot,
              radius: 28,
              child: const Text(
                'CREATE PROJECT',
                style: TextStyle(
                  fontSize: 14,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picker(String label, String value, {required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Palette.cyan,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20, color: Colors.white54),
          ],
        ),
      ),
    );
  }
}
