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


edit('pubspec.yaml', [(
    "  cupertino_icons: ^1.0.8\n  image: ^4.2.0",
    "  cupertino_icons: ^1.0.8\n  ffmpeg_kit_flutter_new_min: ^4.0.0\n  image: ^4.2.0",
)])

edit('lib/samples.dart', [
    (
        "const String stickmanWalk = '''",
        r"""/// The easiest script. One order per line, with a note on each line.
const String firstScript = '''
// START HERE
// A script is a list of orders, one on each line.
// The canvas is 1000 wide and 1000 tall.
// x goes right, y goes down.

color #101820      // ink color
width 10           // line thickness

circle 500 500 200 // x, y, radius (outline)
dot 500 500 40     // x, y, radius (filled)
line 200 800 800 800

// A "frame" line ends this picture and starts the next one.
frame

// Change one number and run again to see what it does.
color #e53935
circle 500 500 120
frame
''';\n\nconst String stickmanWalk = '''""",
    ),
    (
        "const List<Sample> samples = <Sample>[\n  Sample('Stickman walk', stickmanWalk),",
        "const List<Sample> samples = <Sample>[\n  Sample('Start here', firstScript),\n  Sample('Stickman walk', stickmanWalk),",
    ),
])

print('PATCH 2 OK')
