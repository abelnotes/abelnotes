/// What may come next in the LaTeX a formula model writes, so that what it
/// writes always typesets: groups closed, arguments given, one exponent and
/// one index per symbol, `&` and `\\` only inside a matrix.
library;

/// Commands that take that many arguments, always in braces: so the labels the
/// models learnt from write them.
const _args = {
  r'\frac': 2,
  r'\sqrt': 1,
  r'\hat': 1,
  r'\tilde': 1,
  r'\vec': 1,
  r'\dot': 1,
  r'\overline': 1,
  r'\underline': 1,
  r'\mathbb': 1,
};

/// What `\not` can strike through.
const _relations = {
  '=', '<', '>', r'\in', r'\ni', r'\equiv', r'\sim', r'\simeq', r'\approx', r'\cong', //
  r'\subset', r'\supset', r'\subseteq', r'\supseteq',
};

const _matrix = ['{', 'm', 'a', 't', 'r', 'i', 'x', '}'];

enum _Kind { top, group, option, matrix }

class _Frame {
  _Frame(this.kind, {this.then = 0});
  final _Kind kind;

  /// Arguments still due once this one closes.
  final int then;

  /// The current symbol already has an exponent, an index.
  bool sup = false, sub = false;
}

class LatexGrammar {
  final _stack = [_Frame(_Kind.top)];

  /// Arguments due now; [_root]: a `[3]` may come before.
  var _due = 0;
  var _root = false;

  /// After `\not`.
  var _struck = false;

  /// What is left to write of `{matrix}`; [_opens] after `\begin`.
  List<String> _name = const [];
  var _opens = false;

  /// Inside `{matrix}`, where a space would change the name.
  bool get naming => _name.isNotEmpty;

  /// Whether [token] may come next. Null asks about the end.
  bool allows(String? token) {
    if (_name.isNotEmpty) return token == _name.first;
    if (_struck) return _relations.contains(token);
    if (token == null) return _due == 0 && _stack.length == 1;
    if (_due > 0) return token == '{' || (_root && token == '[');
    final f = _stack.last;
    // The index of a root is a plain one.
    if (f.kind == _Kind.option) return token == ']' || RegExp(r'^[0-9a-zA-Z+-]$').hasMatch(token);
    return switch (token) {
      '}' => f.kind == _Kind.group,
      '&' || r'\\' || r'\end' => f.kind == _Kind.matrix,
      '^' => !f.sup,
      '_' => !f.sub,
      _ => true,
    };
  }

  /// Takes [token], which must be allowed.
  void add(String token) {
    if (_name.isNotEmpty) {
      _name = _name.sublist(1);
      if (_name.isNotEmpty) return;
      if (_opens) {
        _stack.add(_Frame(_Kind.matrix));
      } else {
        _stack.removeLast();
      }
      return;
    }
    if (_struck) {
      _struck = false;
      return;
    }
    if (_due > 0) {
      _stack.add(token == '[' ? _Frame(_Kind.option) : _Frame(_Kind.group, then: _due - 1));
      _due = 0;
      return;
    }
    final f = _stack.last;
    switch (token) {
      case '^':
        f.sup = true;
        _need(1);
      case '_':
        f.sub = true;
        _need(1);
      case '}':
        _stack.removeLast();
        _need(f.then);
      case ']' when f.kind == _Kind.option:
        _stack.removeLast();
        _need(1);
      case r'\begin' || r'\end':
        f.sup = f.sub = false;
        _name = _matrix;
        _opens = token == r'\begin';
      default:
        f.sup = f.sub = false;
        if (token == '{') {
          _stack.add(_Frame(_Kind.group));
        } else {
          _need(_args[token] ?? 0);
          _root = token == r'\sqrt';
          _struck = token == r'\not';
        }
    }
  }

  void _need(int n) {
    _due = n;
    _root = false;
  }

  /// The tokens that end what is open.
  List<String> close() {
    final out = <String>[];
    void put(String t) {
      out.add(t);
      add(t);
    }

    while (!allows(null)) {
      if (_name.isNotEmpty) {
        put(_name.first);
      } else if (_struck) {
        put('=');
      } else if (_due > 0) {
        put('{');
      } else {
        put(switch (_stack.last.kind) { _Kind.option => ']', _Kind.matrix => r'\end', _ => '}' });
      }
    }
    return out;
  }
}

/// [latex] without the tokens that cannot stand where they are and with what
/// it left open closed, so a near miss still typesets.
String repairLatex(String latex) {
  final g = LatexGrammar(), out = <String>[];
  for (final t in latexTokens(latex)) {
    if (t.trim().isEmpty) {
      if (g.naming) continue;
    } else {
      if (!g.allows(t)) continue;
      g.add(t);
    }
    out.add(t);
  }
  return (out..addAll(g.close())).join();
}

/// Splits into commands (`\frac`, `\{`, `\\`), single characters and
/// whitespace, so joining the tokens gives back the input exactly.
List<String> latexTokens(String s) {
  final out = <String>[];
  var i = 0;
  while (i < s.length) {
    var j = i + 1;
    if (s[i] == r'\' && j < s.length) {
      if (_isLetter(s.codeUnitAt(j))) {
        while (j < s.length && _isLetter(s.codeUnitAt(j))) {
          j++;
        }
      } else {
        j++;
      }
    }
    out.add(s.substring(i, j));
    i = j;
  }
  return out;
}

bool _isLetter(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
