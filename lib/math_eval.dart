import 'dart:math' as math;

/// Minimal numeric expression evaluator — not a CAS. It exists only to let
/// [VimResidualChecker] plug numbers into the model's own algebra and check
/// whether the equation actually balances, instead of trusting that
/// well-formatted output is correct math.
class MathEvalException implements Exception {
  final String message;
  MathEvalException(this.message);
  @override
  String toString() => message;
}

class MathExpr {
  final _Node _root;

  MathExpr._(this._root);

  factory MathExpr.parse(String source) {
    final cleaned = _preprocess(source);
    final tokens = _tokenize(cleaned);
    final parser = _Parser(tokens);
    final root = parser.parseExpression();
    parser.expectEnd();
    return MathExpr._(root);
  }

  num evaluate(Map<String, num> vars) => _root.eval(vars);

  static const Map<String, String> _superscripts = {
    '⁰': '0', '¹': '1', '²': '2', '³': '3', '⁴': '4',
    '⁵': '5', '⁶': '6', '⁷': '7', '⁸': '8', '⁹': '9',
  };

  static String _preprocess(String input) {
    var s = input.trim();
    if (s.isEmpty) throw MathEvalException('Empty expression');
    s = s
        .replaceAll(r'$$', '')
        .replaceAll(r'\[', '')
        .replaceAll(r'\]', '')
        .replaceAll('·', '*')
        .replaceAll('×', '*')
        .replaceAll('−', '-')
        .replaceAll('–', '-');
    s = s.replaceAllMapped(
      RegExp(r'√\s*\(([^()]*(?:\([^()]*\)[^()]*)*)\)'),
      (m) => 'sqrt(${m.group(1)})',
    );
    s = s.replaceAllMapped(
      RegExp(r'√\s*([a-zA-Z0-9.]+)'),
      (m) => 'sqrt(${m.group(1)})',
    );
    s = s.replaceAllMapped(
      RegExp('[${_superscripts.keys.join()}]+'),
      (m) => '^${m.group(0)!.split('').map((c) => _superscripts[c]!).join()}',
    );
    s = s.replaceAll(RegExp(r'\s+'), '');
    // Implicit multiplication: "2x", "(2/15)x", "3(x+1)", ")(x" etc.
    s = s.replaceAllMapped(
      RegExp(r'(?<=[0-9)])(?=[a-zA-Z(])'),
      (_) => '*',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<=\))(?=[0-9])'),
      (_) => '*',
    );
    return s;
  }

  static List<_Token> _tokenize(String s) {
    final tokens = <_Token>[];
    var i = 0;
    while (i < s.length) {
      final c = s[i];
      if (RegExp(r'[0-9.]').hasMatch(c)) {
        final start = i;
        while (i < s.length && RegExp(r'[0-9.]').hasMatch(s[i])) {
          i++;
        }
        tokens.add(_Token(_TokType.number, s.substring(start, i)));
        continue;
      }
      if (RegExp(r'[a-zA-Z_]').hasMatch(c)) {
        final start = i;
        while (i < s.length && RegExp(r'[a-zA-Z0-9_]').hasMatch(s[i])) {
          i++;
        }
        tokens.add(_Token(_TokType.ident, s.substring(start, i)));
        continue;
      }
      switch (c) {
        case '+':
          tokens.add(_Token(_TokType.plus, c));
          break;
        case '-':
          tokens.add(_Token(_TokType.minus, c));
          break;
        case '*':
          tokens.add(_Token(_TokType.star, c));
          break;
        case '/':
          tokens.add(_Token(_TokType.slash, c));
          break;
        case '^':
          tokens.add(_Token(_TokType.caret, c));
          break;
        case '(':
          tokens.add(_Token(_TokType.lparen, c));
          break;
        case ')':
          tokens.add(_Token(_TokType.rparen, c));
          break;
        case ',':
          tokens.add(_Token(_TokType.comma, c));
          break;
        default:
          throw MathEvalException('Unsupported character "$c" in expression');
      }
      i++;
    }
    tokens.add(_Token(_TokType.end, ''));
    return tokens;
  }
}

enum _TokType { number, ident, plus, minus, star, slash, caret, lparen, rparen, comma, end }

class _Token {
  final _TokType type;
  final String text;
  const _Token(this.type, this.text);
}

abstract class _Node {
  num eval(Map<String, num> vars);
}

class _NumNode extends _Node {
  final num value;
  _NumNode(this.value);
  @override
  num eval(Map<String, num> vars) => value;
}

class _VarNode extends _Node {
  final String name;
  _VarNode(this.name);
  @override
  num eval(Map<String, num> vars) {
    final v = vars[name];
    if (v == null) throw MathEvalException('Unknown variable "$name"');
    return v;
  }
}

class _NegNode extends _Node {
  final _Node child;
  _NegNode(this.child);
  @override
  num eval(Map<String, num> vars) => -child.eval(vars);
}

class _BinNode extends _Node {
  final String op;
  final _Node left;
  final _Node right;
  _BinNode(this.op, this.left, this.right);
  @override
  num eval(Map<String, num> vars) {
    final l = left.eval(vars);
    final r = right.eval(vars);
    switch (op) {
      case '+':
        return l + r;
      case '-':
        return l - r;
      case '*':
        return l * r;
      case '/':
        return l / r;
      case '^':
        return math.pow(l, r);
      default:
        throw MathEvalException('Unknown operator "$op"');
    }
  }
}

const _builtinFunctions = {
  'sqrt', 'sin', 'cos', 'tan', 'exp', 'ln', 'log', 'abs',
};

class _CallNode extends _Node {
  final String name;
  final List<_Node> args;
  _CallNode(this.name, this.args);
  @override
  num eval(Map<String, num> vars) {
    if (args.length != 1) {
      throw MathEvalException('Function "$name" expects exactly one argument');
    }
    final x = args.first.eval(vars).toDouble();
    switch (name) {
      case 'sqrt':
        return math.sqrt(x);
      case 'sin':
        return math.sin(x);
      case 'cos':
        return math.cos(x);
      case 'tan':
        return math.tan(x);
      case 'exp':
        return math.exp(x);
      case 'ln':
        return math.log(x);
      case 'log':
        return math.log(x) / math.ln10;
      case 'abs':
        return x.abs();
      default:
        throw MathEvalException('Unsupported function "$name"');
    }
  }
}

class _Parser {
  final List<_Token> tokens;
  int pos = 0;
  _Parser(this.tokens);

  _Token get _cur => tokens[pos];

  void expectEnd() {
    if (_cur.type != _TokType.end) {
      throw MathEvalException('Unexpected trailing input near "${_cur.text}"');
    }
  }

  _Node parseExpression() {
    var node = _parseTerm();
    while (_cur.type == _TokType.plus || _cur.type == _TokType.minus) {
      final op = _cur.text;
      pos++;
      node = _BinNode(op, node, _parseTerm());
    }
    return node;
  }

  _Node _parseTerm() {
    var node = _parseUnary();
    while (_cur.type == _TokType.star || _cur.type == _TokType.slash) {
      final op = _cur.text;
      pos++;
      node = _BinNode(op, node, _parseUnary());
    }
    return node;
  }

  _Node _parseUnary() {
    if (_cur.type == _TokType.minus) {
      pos++;
      return _NegNode(_parseUnary());
    }
    if (_cur.type == _TokType.plus) {
      pos++;
      return _parseUnary();
    }
    return _parsePower();
  }

  _Node _parsePower() {
    final base = _parsePrimary();
    if (_cur.type == _TokType.caret) {
      pos++;
      final exp = _parseUnary();
      return _BinNode('^', base, exp);
    }
    return base;
  }

  _Node _parsePrimary() {
    if (_cur.type == _TokType.number) {
      final v = num.parse(_cur.text);
      pos++;
      return _NumNode(v);
    }
    if (_cur.type == _TokType.lparen) {
      pos++;
      final node = parseExpression();
      if (_cur.type != _TokType.rparen) {
        throw MathEvalException('Expected ")"');
      }
      pos++;
      return node;
    }
    if (_cur.type == _TokType.ident) {
      final name = _cur.text;
      pos++;
      if (_cur.type == _TokType.lparen) {
        pos++;
        final args = <_Node>[parseExpression()];
        while (_cur.type == _TokType.comma) {
          pos++;
          args.add(parseExpression());
        }
        if (_cur.type != _TokType.rparen) {
          throw MathEvalException('Expected ")" after arguments to "$name"');
        }
        pos++;
        if (!_builtinFunctions.contains(name)) {
          throw MathEvalException('Unsupported function "$name"');
        }
        return _CallNode(name, args);
      }
      return _VarNode(name);
    }
    throw MathEvalException('Unexpected token "${_cur.text}"');
  }
}
