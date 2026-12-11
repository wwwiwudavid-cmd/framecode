/// Ready-made scripts that show what the language can do.
class Sample {
  const Sample(this.name, this.code);

  final String name;
  final String code;
}

/// The easiest script. One order per line, with a note on each line.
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
''';

const String stickmanWalk = '''
// Stickman walk cycle
// Every loop makes one frame.
color #1b1b1b
width 10

for i = 0 to 23 {
  clear
  let t = i * 15
  let swing = 110 * sin(t + 90)

  // head
  circle 500 250 55

  // body
  line 500 305 500 520

  // arms
  line 500 360 500 + swing 470
  line 500 360 500 - swing 470

  // legs
  line 500 520 500 + swing 700
  line 500 520 500 - swing 700

  frame
}
''';

const String bouncingBall = '''
// A ball that bounces and squashes
color #e53935
width 8

for i = 0 to 35 {
  clear
  let t = i * 10
  let h = abs(sin(t))
  let y = 780 - 520 * h
  let squash = 1 + 0.25 * (1 - h)

  // floor
  color #9e9e9e
  width 6
  line 120 800 880 800

  // ball
  color #e53935
  width 8
  dot 500 y 70 * squash
  frame
}
''';

const String spinningSquare = '''
// A square that turns and changes color
width 12

for i = 0 to 23 {
  clear
  let a = i * 15
  let r = 220
  let x1 = 500 + r * cos(a)
  let y1 = 500 + r * sin(a)
  let x2 = 500 + r * cos(a + 90)
  let y2 = 500 + r * sin(a + 90)
  let x3 = 500 + r * cos(a + 180)
  let y3 = 500 + r * sin(a + 180)
  let x4 = 500 + r * cos(a + 270)
  let y4 = 500 + r * sin(a + 270)

  color #6c4df6
  poly x1 y1 x2 y2 x3 y3 x4 y4
  poly x1 y1 x4 y4 x3 y3 x2 y2

  color #ffb300
  circle 500 500 40
  frame
}
''';

const String helloText = '''
// Text that slides in
color #1b1b1b
width 6

for i = 0 to 15 {
  clear
  let x = -300 + i * 60
  text x 480 "FrameCode" 90
  frame
}
''';

const List<Sample> samples = <Sample>[
  Sample('Start here', firstScript),
  Sample('Stickman walk', stickmanWalk),
  Sample('Bouncing ball', bouncingBall),
  Sample('Spinning square', spinningSquare),
  Sample('Sliding text', helloText),
];
