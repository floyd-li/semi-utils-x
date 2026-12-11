// 表达式语法（03 §3.2 EBNF，递归下降）。
// or_expr := postfix ("or" postfix)* —— 过滤器优先级高于 or（Jinja 语义）。
// 嵌套深度 ≤ 32（02 §9 求值器限制，入口计数）。

import '../../errors.dart';
import 'lexer.dart';

sealed class Expr {
  const Expr();
}

class Lit extends Expr {
  const Lit(this.value);
  final Object? value;
}

class VarPath extends Expr {
  const VarPath(this.parts);
  final List<String> parts;
}

class Call extends Expr {
  const Call(this.name, this.args);
  final String name;
  final List<Expr> args;
}

class MethodCall extends Expr {
  const MethodCall(this.target, this.name, this.args);
  final Expr target;
  final String name;
  final List<Expr> args;
}

class AttrAccess extends Expr {
  const AttrAccess(this.target, this.name);
  final Expr target;
  final String name;
}

class IndexAccess extends Expr {
  const IndexAccess(this.target, this.index);
  final Expr target;
  final Expr index;
}

class SliceAccess extends Expr {
  const SliceAccess(this.target, this.start, this.end);
  final Expr target;
  final Expr? start;
  final Expr? end;
}

class FilterApply extends Expr {
  const FilterApply(this.target, this.name, this.args);
  final Expr target;
  final String name;
  final List<Expr> args;
}

class ListLit extends Expr {
  const ListLit(this.items);
  final List<Expr> items;
}

class OrExpr extends Expr {
  const OrExpr(this.left, this.right);
  final Expr left;
  final Expr right;
}

class Negate extends Expr {
  const Negate(this.operand);
  final Expr operand;
}

class Parser {
  Parser(this.toks);

  final List<Tok> toks;
  int _p = 0;
  int _depth = 0;

  static const int maxDepth = 32;

  Expr parse() {
    final e = _parseOr();
    if (_cur.type != TokType.eof) {
      throw TemplateError('表达式后有多余内容', offset: _cur.pos);
    }
    return e;
  }

  Tok get _cur => toks[_p];

  Tok _eat(TokType t) {
    if (_cur.type != t) {
      throw TemplateError('期望 $t，得到 ${_cur.type}', offset: _cur.pos);
    }
    return toks[_p++];
  }

  bool _is(TokType t) => _cur.type == t;

  bool _isKw(String kw) => _cur.type == TokType.ident && _cur.text == kw;

  Expr _parseOr() {
    _depth++;
    if (_depth > maxDepth) {
      throw const TemplateError('表达式嵌套深度 > $maxDepth');
    }
    var left = _parsePostfix();
    while (_isKw('or')) {
      _p++;
      final right = _parsePostfix();
      left = OrExpr(left, right);
    }
    _depth--;
    return left;
  }

  Expr _parsePostfix() {
    var e = _parsePrimary();
    loop:
    while (true) {
      switch (_cur.type) {
        case TokType.dot:
          _p++;
          final name = _eat(TokType.ident);
          if (_is(TokType.lparen)) {
            _p++;
            e = MethodCall(e, name.text!, _parseArgs());
          } else {
            e = AttrAccess(e, name.text!);
          }
        case TokType.lbracket:
          _p++;
          if (_is(TokType.colon)) {
            _p++;
            final end = _is(TokType.rbracket) ? null : _parseOr();
            _eat(TokType.rbracket);
            e = SliceAccess(e, null, end);
          } else {
            final start = _parseOr();
            if (_is(TokType.colon)) {
              _p++;
              final end = _is(TokType.rbracket) ? null : _parseOr();
              _eat(TokType.rbracket);
              e = SliceAccess(e, start, end);
            } else {
              _eat(TokType.rbracket);
              e = IndexAccess(e, start);
            }
          }
        case TokType.pipe:
          _p++;
          final name = _eat(TokType.ident);
          var args = const <Expr>[];
          if (_is(TokType.lparen)) {
            _p++;
            args = _parseArgs();
          }
          e = FilterApply(e, name.text!, args);
        default:
          break loop;
      }
    }
    return e;
  }

  List<Expr> _parseArgs() {
    final args = <Expr>[];
    if (_is(TokType.rparen)) {
      _p++;
      return args;
    }
    while (true) {
      args.add(_parseOr());
      if (_is(TokType.comma)) {
        _p++;
        continue;
      }
      _eat(TokType.rparen);
      return args;
    }
  }

  Expr _parsePrimary() {
    switch (_cur.type) {
      case TokType.intLit:
        final v = _cur.numValue!;
        _p++;
        return Lit(v);
      case TokType.floatLit:
        final v = _cur.numValue!;
        _p++;
        return Lit(v);
      case TokType.strLit:
        final v = _cur.text!;
        _p++;
        return Lit(v);
      case TokType.minus:
        _p++;
        return Negate(_parsePrimary());
      case TokType.lparen:
        _p++;
        final e = _parseOr();
        _eat(TokType.rparen);
        return e;
      case TokType.lbracket:
        _p++;
        final items = <Expr>[];
        if (_is(TokType.rbracket)) {
          _p++;
          return ListLit(items);
        }
        while (true) {
          items.add(_parseOr());
          if (_is(TokType.comma)) {
            _p++;
            continue;
          }
          _eat(TokType.rbracket);
          return ListLit(items);
        }
      case TokType.ident:
        final name = _cur.text!;
        _p++;
        if (_is(TokType.lparen)) {
          _p++;
          return Call(name, _parseArgs());
        }
        if (name == 'true') return const Lit(true);
        if (name == 'false') return const Lit(false);
        if (name == 'none' || name == 'None') return const Lit(null);
        return VarPath([name]);
      default:
        throw TemplateError('意外的 token ${_cur.type}', offset: _cur.pos);
    }
  }
}

Expr parseExpression(String src) => Parser(lex(src)).parse();
