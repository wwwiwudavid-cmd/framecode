import 'dart:math' as math;
import 'dart:ui';

import '../models/frame.dart';

/// A problem in the user's script. [line] is 1-based, or 0 when unknown.
class ScriptError implements Exception {
  ScriptError(this.message, this.line);

  final String message;
  final int line;

  @override
  String toString() => line > 0 ? 'Line $line: $message' : message;
}

/// Turns a script into a list of frames. This is a small language written in
/// Dart, not JavaScript, so it runs fast and never blocks the UI thread.
class ScriptEngine {
  static const int maxFrames = 600;

  static List<Frame> run(String source) {
    final List<Token> tokens = _Lexer(source).scan();
    final List<Stmt> program = _Parser(tokens).parseProgram();
    final Interp interp = Interp();
    for (final Stmt stmt in program) {
      stmt.exec(interp);
    }
    interp.finish();
    return interp.frames;
  }
}

// ---------------------------------------------------------------------------
// Tokens
// ---------------------------------------------------------------------------

enum TokType { number, ident, string, color, punct, newline, eof }

class Token {
  const Token(this.type, this.text, this.line, {this.value});

  final TokType type;
  final String text;
  final int line;
  final double? value;
}

class _Lexer {
  _Lexer(this.src);

  final String src;
  int _i = 0;
  int _line = 1;

  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  static bool _isLetter(String c) {
    final int u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || u == 95;
  }

  static bool _isHex(String c) {
    final int u = c.codeUnitAt(0);
    return _isDigit(c) || (u >= 65 && u <= 70) || (u >= 97 && u <= 102);
  }

  List<Token> scan() {
    final List<Token> out = <Token>[];
    while (_i < src.length) {
      final String c = src[_i];

      if (c == '\n') {
        out.add(Token(TokType.newline, '\n', _line));
        _line++;
        _i++;
        continue;
      }
      if (c == ' ' || c == '\t' || c == '\r') {
        _i++;
        continue;
      }
      if (c == '/' && _i + 1 < src.length && src[_i + 1] == '/') {
        while (_i < src.length && src[_i] != '\n') {
          _i++;
        }
        continue;
      }
      if (c == '#') {
        final int start = _i;
        _i++;
        while (_i < src.length && _isHex(src[_i])) {
          _i++;
        }
        out.add(Token(TokType.color, src.substring(start, _i), _line));
        continue;
      }
      if (_isDigit(c) || (c == '.' && _i + 1 < src.length && _isDigit(src[_i + 1]))) {
        final int start = _i;
        while (_i < src.length && (_isDigit(src[_i]) || src[_i] == '.')) {
          _i++;
        }
        final String text = src.substring(start, _i);
        out.add(Token(TokType.number, text, _line, value: double.tryParse(text)));
        continue;
      }
      if (_isLetter(c)) {
        final int start = _i;
        while (_i < src.length && (_isLetter(src[_i]) || _isDigit(src[_i]))) {
          _i++;
        }
        out.add(Token(TokType.ident, src.substring(start, _i), _line));
        continue;
      }
      if (c == '"' || c == "'") {
        final String quote = c;
        _i++;
        final StringBuffer buf = StringBuffer();
        while (_i < src.length && src[_i] != quote) {
          buf.write(src[_i]);
          _i++;
        }
        if (_i >= src.length) {
          throw ScriptError('This text has no closing quote.', _line);
        }
        _i++;
        out.add(Token(TokType.string, buf.toString(), _line));
        continue;
      }
      if ('(){}[],=+-*/<>'.contains(c)) {
        out.add(Token(TokType.punct, c, _line));
        _i++;
        continue;
      }
      throw ScriptError('I do not know the character "$c".', _line);
    }
    out.add(Token(TokType.eof, '', _line));
    return out;
  }
}

// ---------------------------------------------------------------------------
// Statements
// ---------------------------------------------------------------------------

abstract class Stmt {
  const Stmt(this.line);

  final int line;

  void exec(Interp it);
}

class ClearStmt extends Stmt {
  const ClearStmt(super.line);

  @override
  void exec(Interp it) => it.ops.clear();
}

class FrameStmt extends Stmt {
  const FrameStmt(super.line);

  @override
  void exec(Interp it) => it.endFrame();
}

class HoldStmt extends Stmt {
  const HoldStmt(super.line, this.count);

  final Expr count;

  @override
  void exec(Interp it) {
    final int n = count.eval(it).round();
    if (n < 1) return;
    it.endFrame();
    final Frame last = it.frames.last;
    for (int i = 1; i < n; i++) {
      if (it.frames.length >= ScriptEngine.maxFrames) {
        throw ScriptError('Too many frames. The limit is ${ScriptEngine.maxFrames}.', line);
      }
      it.frames.add(last.copy());
    }
  }
}

class SetColorStmt extends Stmt {
  const SetColorStmt(super.line, this.color);

  final Color color;

  @override
  void exec(Interp it) => it.color = color;
}

class SetWidthStmt extends Stmt {
  const SetWidthStmt(super.line, this.width);

  final Expr width;

  @override
  void exec(Interp it) => it.width = width.eval(it).clamp(0.5, 400);
}

class CircleStmt extends Stmt {
  const CircleStmt(super.line, this.x, this.y, this.r, {this.fill = false});

  final Expr x;
  final Expr y;
  final Expr r;
  final bool fill;

  @override
  void exec(Interp it) {
    it.tick(line);
    it.ops.add(CircleOp(
      Offset(x.eval(it), y.eval(it)),
      r.eval(it).abs(),
      it.color,
      it.width,
      fill: fill,
    ));
  }
}

class LineStmt extends Stmt {
  const LineStmt(super.line, this.x1, this.y1, this.x2, this.y2);

  final Expr x1;
  final Expr y1;
  final Expr x2;
  final Expr y2;

  @override
  void exec(Interp it) {
    it.tick(line);
    it.ops.add(LineOp(
      Offset(x1.eval(it), y1.eval(it)),
      Offset(x2.eval(it), y2.eval(it)),
      it.color,
      it.width,
    ));
  }
}

class RectStmt extends Stmt {
  const RectStmt(super.line, this.x, this.y, this.w, this.h, {this.fill = false});

  final Expr x;
  final Expr y;
  final Expr w;
  final Expr h;
  final bool fill;

  @override
  void exec(Interp it) {
    it.tick(line);
    it.ops.add(RectOp(
      Rect.fromLTWH(x.eval(it), y.eval(it), w.eval(it), h.eval(it)),
      it.color,
      it.width,
      fill: fill,
    ));
  }
}

class PolyStmt extends Stmt {
  const PolyStmt(super.line, this.coords);

  final List<Expr> coords;

  @override
  void exec(Interp it) {
    it.tick(line);
    final List<Offset> points = <Offset>[];
    for (int i = 0; i + 1 < coords.length; i += 2) {
      points.add(Offset(coords[i].eval(it), coords[i + 1].eval(it)));
    }
    if (points.length < 2) {
      throw ScriptError('Poly needs at least two points, like: poly 100 100 200 200', line);
    }
    it.ops.add(PolyOp(points, it.color, it.width));
  }
}

class TextStmt extends Stmt {
  const TextStmt(super.line, this.x, this.y, this.text, this.size);

  final Expr x;
  final Expr y;
  final String text;
  final Expr size;

  @override
  void exec(Interp it) {
    it.tick(line);
    it.ops.add(TextOp(
      Offset(x.eval(it), y.eval(it)),
      text,
      size.eval(it).abs(),
      it.color,
    ));
  }
}

class LetStmt extends Stmt {
  const LetStmt(super.line, this.name, this.value);

  final String name;
  final Expr value;

  @override
  void exec(Interp it) => it.vars[name] = value.eval(it);
}

class RepeatStmt extends Stmt {
  const RepeatStmt(super.line, this.count, this.body);

  final Expr count;
  final List<Stmt> body;

  @override
  void exec(Interp it) {
    final int n = count.eval(it).round();
    for (int i = 0; i < n; i++) {
      it.tick(line);
      for (final Stmt stmt in body) {
        stmt.exec(it);
      }
    }
  }
}

class ForStmt extends Stmt {
  const ForStmt(super.line, this.name, this.from, this.to, this.step, this.body);

  final String name;
  final Expr from;
  final Expr to;
  final Expr step;
  final List<Stmt> body;

  @override
  void exec(Interp it) {
    final double start = from.eval(it);
    final double end = to.eval(it);
    final double by = step.eval(it);
    if (by == 0) {
      throw ScriptError('The step of a for loop cannot be 0.', line);
    }
    final bool up = by > 0;
    double value = start;
    int guard = 0;
    while (up ? value <= end + 1e-9 : value >= end - 1e-9) {
      it.vars[name] = value;
      for (final Stmt stmt in body) {
        stmt.exec(it);
      }
      value += by;
      if (++guard > 20000) {
        throw ScriptError('This loop runs too many times.', line);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Expressions
// ---------------------------------------------------------------------------

abstract class Expr {
  const Expr();

  double eval(Interp it);
}

class NumExpr extends Expr {
  const NumExpr(this.value);

  final double value;

  @override
  double eval(Interp it) => value;
}

class VarExpr extends Expr {
  const VarExpr(this.name);

  final String name;

  @override
  double eval(Interp it) {
    final double? v = it.vars[name];
    if (v == null) {
      throw ScriptError('I do not know the name "$name". Use let to make it.', 0);
    }
    return v;
  }
}

class UnaryExpr extends Expr {
  const UnaryExpr(this.op, this.value);

  final String op;
  final Expr value;

  @override
  double eval(Interp it) {
    final double v = value.eval(it);
    return op == '-' ? -v : v;
  }
}

class BinExpr extends Expr {
  const BinExpr(this.op, this.left, this.right);

  final String op;
  final Expr left;
  final Expr right;

  @override
  double eval(Interp it) {
    final double a = left.eval(it);
    final double b = right.eval(it);
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      case '/':
        if (b == 0) throw ScriptError('You cannot divide by 0.', 0);
        return a / b;
      case '<':
        return a < b ? 1 : 0;
      case '>':
        return a > b ? 1 : 0;
    }
    return 0;
  }
}

class CallExpr extends Expr {
  const CallExpr(this.name, this.args);

  final String name;
  final List<Expr> args;

  @override
  double eval(Interp it) {
    final List<double> a = args.map((Expr e) => e.eval(it)).toList();
    switch (name) {
      case 'sin':
        return math.sin(_rad(a, name));
      case 'cos':
        return math.cos(_rad(a, name));
      case 'tan':
        return math.tan(_rad(a, name));
      case 'abs':
        return _one(a, name).abs();
      case 'floor':
        return _one(a, name).floorToDouble();
      case 'round':
        return _one(a, name).roundToDouble();
      case 'sqrt':
        return math.sqrt(_one(a, name).abs());
      case 'min':
        return math.min(_two(a, name)[0], _two(a, name)[1]);
      case 'max':
        return math.max(_two(a, name)[0], _two(a, name)[1]);
      case 'random':
        return math.Random().nextDouble();
    }
    throw ScriptError('I do not know the function "$name".', 0);
  }

  static double _rad(List<double> a, String name) => _one(a, name) * math.pi / 180;

  static double _one(List<double> a, String name) {
    if (a.length != 1) throw ScriptError('$name needs one number.', 0);
    return a.first;
  }

  static List<double> _two(List<double> a, String name) {
    if (a.length != 2) throw ScriptError('$name needs two numbers.', 0);
    return a;
  }
}

// ---------------------------------------------------------------------------
// Parser
// ---------------------------------------------------------------------------

class _Parser {
  _Parser(this.tokens);

  final List<Token> tokens;
  int _p = 0;

  Token get _cur => tokens[_p];

  bool _isPunct(String v) => _cur.type == TokType.punct && _cur.text == v;

  bool _isWord(String v) => _cur.type == TokType.ident && _cur.text.toLowerCase() == v;

  bool get _atEnd =>
      _cur.type == TokType.newline || _cur.type == TokType.eof || _isPunct('}');

  Token _advance() {
    final Token t = tokens[_p];
    if (_p < tokens.length - 1) _p++;
    return t;
  }

  void _skipNewlines() {
    while (_cur.type == TokType.newline) {
      _advance();
    }
  }

  void _expectPunct(String v) {
    if (!_isPunct(v)) {
      throw ScriptError('I expected "$v" here.', _cur.line);
    }
    _advance();
  }

  List<Stmt> parseProgram() {
    final List<Stmt> out = <Stmt>[];
    _skipNewlines();
    while (_cur.type != TokType.eof) {
      out.add(_statement());
      _skipNewlines();
    }
    return out;
  }

  List<Stmt> _block() {
    _expectPunct('{');
    final List<Stmt> out = <Stmt>[];
    _skipNewlines();
    while (!_isPunct('}')) {
      if (_cur.type == TokType.eof) {
        throw ScriptError('This block has no closing "}".', _cur.line);
      }
      out.add(_statement());
      _skipNewlines();
    }
    _expectPunct('}');
    return out;
  }

  Stmt _statement() {
    final Token t = _cur;
    if (t.type != TokType.ident) {
      throw ScriptError('A line must start with a command, like circle or line.', t.line);
    }
    final String name = t.text.toLowerCase();
    _advance();

    switch (name) {
      case 'clear':
        return ClearStmt(t.line);
      case 'frame':
        return FrameStmt(t.line);
      case 'color':
        return SetColorStmt(t.line, _color());
      case 'width':
        return SetWidthStmt(t.line, _expr());
      case 'circle':
        return CircleStmt(t.line, _expr(), _expr(), _expr());
      case 'dot':
        return CircleStmt(t.line, _expr(), _expr(), _expr(), fill: true);
      case 'line':
        return LineStmt(t.line, _expr(), _expr(), _expr(), _expr());
      case 'rect':
        return RectStmt(t.line, _expr(), _expr(), _expr(), _expr());
      case 'fillrect':
        return RectStmt(t.line, _expr(), _expr(), _expr(), _expr(), fill: true);
      case 'poly':
        return PolyStmt(t.line, _coords());
      case 'text':
        return _text(t.line);
      case 'hold':
        return HoldStmt(t.line, _expr());
      case 'let':
        return _let(t.line);
      case 'repeat':
        return RepeatStmt(t.line, _expr(), _block());
      case 'for':
        return _for(t.line);
    }
    throw ScriptError('I do not know the command "$name".', t.line);
  }

  Stmt _text(int line) {
    final Expr x = _expr();
    final Expr y = _expr();
    if (_cur.type != TokType.string) {
      throw ScriptError('Text needs quotes, like: text 100 100 "Hello"', _cur.line);
    }
    final String value = _advance().text;
    final Expr size = _atEnd ? const NumExpr(48) : _expr();
    return TextStmt(line, x, y, value, size);
  }

  Stmt _let(int line) {
    if (_cur.type != TokType.ident) {
      throw ScriptError('let needs a name, like: let x = 100', _cur.line);
    }
    final String name = _advance().text;
    _expectPunct('=');
    return LetStmt(line, name, _expr());
  }

  Stmt _for(int line) {
    if (_cur.type != TokType.ident) {
      throw ScriptError('for needs a name, like: for i = 0 to 10 { }', _cur.line);
    }
    final String name = _advance().text;
    _expectPunct('=');
    final Expr from = _expr();
    if (!_isWord('to')) {
      throw ScriptError('for needs "to", like: for i = 0 to 10 { }', _cur.line);
    }
    _advance();
    final Expr to = _expr();
    Expr step = const NumExpr(1);
    if (_isWord('step')) {
      _advance();
      step = _expr();
    }
    return ForStmt(line, name, from, to, step, _block());
  }

  List<Expr> _coords() {
    final List<Expr> out = <Expr>[];
    while (!_atEnd) {
      out.add(_expr());
    }
    if (out.length < 4 || out.length.isOdd) {
      throw ScriptError('Poly needs pairs of numbers, like: poly 100 100 200 200', _cur.line);
    }
    return out;
  }

  Color _color() {
    final Token t = _cur;
    if (t.type == TokType.color) {
      _advance();
      String hex = t.text.substring(1);
      if (hex.length == 3) {
        hex = hex.split('').map((String c) => '$c$c').join();
      }
      if (hex.length == 6) hex = 'ff$hex';
      if (hex.length != 8) {
        throw ScriptError('The color "${t.text}" is not valid.', t.line);
      }
      return Color(int.parse(hex, radix: 16));
    }
    if (t.type == TokType.ident) {
      _advance();
      final Color? c = namedColors[t.text.toLowerCase()];
      if (c == null) {
        throw ScriptError('I do not know the color "${t.text}".', t.line);
      }
      return c;
    }
    throw ScriptError('I expected a color, like red or #ff8800.', t.line);
  }

  Expr _expr() => _additive();

  Expr _additive() {
    Expr left = _multiplicative();
    while (_isPunct('+') || _isPunct('-')) {
      final String op = _advance().text;
      left = BinExpr(op, left, _multiplicative());
    }
    return left;
  }

  Expr _multiplicative() {
    Expr left = _unary();
    while (_isPunct('*') || _isPunct('/')) {
      final String op = _advance().text;
      left = BinExpr(op, left, _unary());
    }
    return left;
  }

  Expr _unary() {
    if (_isPunct('-')) {
      _advance();
      return UnaryExpr('-', _unary());
    }
    if (_isPunct('+')) {
      _advance();
      return _unary();
    }
    return _primary();
  }

  Expr _primary() {
    final Token t = _cur;
    if (t.type == TokType.number) {
      _advance();
      return NumExpr(t.value ?? 0);
    }
    if (t.type == TokType.ident) {
      _advance();
      if (_isPunct('(')) {
        _advance();
        final List<Expr> args = <Expr>[];
        if (!_isPunct(')')) {
          args.add(_expr());
          while (_isPunct(',')) {
            _advance();
            args.add(_expr());
          }
        }
        _expectPunct(')');
        return CallExpr(t.text.toLowerCase(), args);
      }
      return VarExpr(t.text);
    }
    if (_isPunct('(')) {
      _advance();
      final Expr e = _expr();
      _expectPunct(')');
      return e;
    }
    throw ScriptError('I expected a number here.', t.line);
  }
}

// ---------------------------------------------------------------------------
// Interpreter state
// ---------------------------------------------------------------------------

class Interp {
  final Map<String, double> vars = <String, double>{};
  Color color = const Color(0xFF1B1B1B);
  double width = 6;
  List<DrawOp> ops = <DrawOp>[];
  final List<Frame> frames = <Frame>[];
  int steps = 0;

  void tick(int line) {
    steps++;
    if (steps > 400000) {
      throw ScriptError('The script runs too long. Check your loops.', line);
    }
  }

  void endFrame() {
    if (frames.length >= ScriptEngine.maxFrames) {
      throw ScriptError('Too many frames. The limit is ${ScriptEngine.maxFrames}.', 0);
    }
    frames.add(Frame(ops: List<DrawOp>.of(ops)));
    ops = <DrawOp>[];
  }

  void finish() {
    if (ops.isNotEmpty) {
      if (frames.length < ScriptEngine.maxFrames) {
        frames.add(Frame(ops: List<DrawOp>.of(ops)));
      }
      ops = <DrawOp>[];
    }
  }
}

/// Colors that a script can use by name.
const Map<String, Color> namedColors = <String, Color>{
  'black': Color(0xFF000000),
  'white': Color(0xFFFFFFFF),
  'red': Color(0xFFE53935),
  'green': Color(0xFF43A047),
  'blue': Color(0xFF1E88E5),
  'yellow': Color(0xFFFDD835),
  'orange': Color(0xFFFB8C00),
  'purple': Color(0xFF8E24AA),
  'pink': Color(0xFFEC407A),
  'brown': Color(0xFF6D4C41),
  'grey': Color(0xFF757575),
  'gray': Color(0xFF757575),
  'cyan': Color(0xFF00ACC1),
  'magenta': Color(0xFFD81B60),
  'navy': Color(0xFF1A237E),
  'skin': Color(0xFFF3C9A6),
};
