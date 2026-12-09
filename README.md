# FrameCode

Draw animations by hand, or write short code that draws every frame for you.

FrameCode is a Flutter app for phones, tablets and desktop. It works like a flip book:
you draw on a canvas, add frames, and play them back. It also has a small code
window. You write a few lines, and the app builds the whole animation frame by frame.

The code engine is written in Dart, not JavaScript, so it runs fast and does not
lag the canvas.

## What it does

- **Draw**: brush, eraser, 11 colors, line width, undo, clear frame.
- **Frames**: add, duplicate and delete frames. Onion skin shows the frame before.
- **Play**: 6, 8, 12, 15 or 24 frames per second.
- **Code**: a small language that draws shapes, lines and text, with loops and math.
- **Save**: export the timeline as an animated GIF and share it.

## Run it

This repository holds the app source. Add the platform folders for the device you
want, then run:

```bash
flutter create .          # adds android/, ios/, web/, linux/ and so on
flutter pub get
flutter run
```

To build a release:

```bash
flutter build apk        # Android
flutter build ios        # iOS (needs a Mac)
flutter build web        # Web
flutter build linux      # Linux desktop
```

## The code language

The canvas is 1000 by 1000. `x` goes right, `y` goes down. Angles are in degrees.
Each `frame` line ends one frame and starts the next.

```text
color #1b1b1b
width 10

for i = 0 to 23 {
  clear
  let swing = 110 * sin(i * 15 + 90)
  circle 500 250 55
  line 500 305 500 520
  line 500 360 500 + swing 470
  line 500 360 500 - swing 470
  frame
}
```

### Commands

| Command | What it does |
| --- | --- |
| `circle x y r` | Circle outline |
| `dot x y r` | Filled circle |
| `line x1 y1 x2 y2` | Straight line |
| `rect x y w h` | Rectangle outline |
| `fillrect x y w h` | Filled rectangle |
| `poly x1 y1 x2 y2 ...` | Shape through the points |
| `text x y "Hello" size` | Text (size is optional) |
| `color red` | Color by name, or `#ff8800` |
| `width 8` | Line width |
| `clear` | Erase the frame you are drawing |
| `frame` | End this frame, start the next |
| `hold 3` | Repeat the last frame 3 times |
| `let x = 10` | Make a number you can use later |
| `repeat 5 { ... }` | Do the block 5 times |
| `for i = 0 to 23 { ... }` | Loop with a counter (`step 2` to skip) |

### Math

`+ - * / ( )`, `sin cos tan` (degrees), `abs floor round sqrt`, `min max random`.

### Colors

`black white red green blue yellow orange purple pink brown grey gray cyan magenta navy skin`

## Project layout

```text
lib/
  main.dart                 app entry
  samples.dart              ready-made scripts
  models/frame.dart         draw operations and frames
  engine/script_engine.dart the language: lexer, parser, interpreter
  engine/renderer.dart      paints a frame
  engine/exporter.dart      builds the GIF
  screens/                  home, editor, code
  widgets/                  canvas and timeline
test/
  script_engine_test.dart   tests for the language
```

## Limits

- Up to 600 frames per animation.
- The GIF is 720 by 720 pixels.
- GIF export needs a phone or a desktop. The web build cannot write a file yet.
- Projects are not saved between app restarts yet.

## License

MIT
