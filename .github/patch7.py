from pathlib import Path


def edit(path, pairs):
    p = Path(path)
    s = p.read_text(encoding='utf-8')
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            raise SystemExit(f'{path}: expected 1 match, got {n}')
        s = s.replace(old, new)
    p.write_text(s, encoding='utf-8')


ROW_OLD = """        Widget row(String code, String text) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: 190, child: Text(code, style: mono)),
                Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
              ],
            ),
          );
        }"""

ROW_NEW = r"""        // Code on its own line keeps the list short and easy to read on a
        // small phone screen.
        Widget row(String code, String text) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(code, style: mono),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(fontSize: 13)),
              ],
            ),
          );
        }"""

HELP_OLD = """                const SizedBox(height: 16),
                row('circle x y r', 'Circle outline.'),"""

HELP_NEW = r"""                const SizedBox(height: 14),
                Text(
                  'First script',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                row('color #101820\nwidth 10\ncircle 500 500 200\nframe',
                    'Ink color, line width, one circle, then the end of the frame.'),
                row('frame', 'Closes the current picture. Add more frames to animate.'),
                row('for i = 0 to 23 {\n  ...\n  frame\n}',
                    'A loop. Each pass makes one frame, so the picture moves by itself.'),
                const SizedBox(height: 10),
                Text('All commands', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                row('circle x y r', 'Circle outline.'),"""

edit('lib/screens/code_screen.dart', [
    (ROW_OLD, ROW_NEW),
    (HELP_OLD, HELP_NEW),
])

print('PATCH 7 OK')
