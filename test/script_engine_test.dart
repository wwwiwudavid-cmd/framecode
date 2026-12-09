import 'package:flutter_test/flutter_test.dart';
import 'package:framecode/engine/script_engine.dart';
import 'package:framecode/models/frame.dart';
import 'package:framecode/samples.dart';

void main() {
  test('the stickman sample makes 24 frames', () {
    final List<Frame> frames = ScriptEngine.run(stickmanWalk);
    expect(frames.length, 24);
    expect(frames.first.ops, isNotEmpty);
  });

  test('variables and math work', () {
    final List<Frame> frames = ScriptEngine.run('let x = 10\ncircle x + 5 20 3\nframe');
    expect(frames.length, 1);
    final CircleOp op = frames.first.ops.first as CircleOp;
    expect(op.center.dx, 15);
    expect(op.center.dy, 20);
  });

  test('hold repeats the last frame', () {
    final List<Frame> frames = ScriptEngine.run('dot 10 10 5\nhold 3');
    expect(frames.length, 3);
  });

  test('a bad command reports the line', () {
    expect(
      () => ScriptEngine.run('circle 1 2 3\nnope 1'),
      throwsA(isA<ScriptError>()),
    );
  });

  test('sin uses degrees', () {
    final List<Frame> frames = ScriptEngine.run('dot 500 + 100 * sin(90) 500 10\nframe');
    final CircleOp op = frames.first.ops.first as CircleOp;
    expect(op.center.dx, closeTo(600, 0.001));
  });
}
