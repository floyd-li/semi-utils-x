// S5 spike · Jinja2 子集表达式求值器（按 docs/design/03-template-schema.md §3 文法）
// 语义对齐 Jinja2 的关键点：
//  - 未定义（Undefined）：渲染为 ''、truthy 为假、default 捕获、字符串化过滤器按 '' 处理
//  - or 返回第一个真值操作数（Python 真值规则）
//  - 过滤器优先级高于 or；列表渲染为 Python repr（"[[0, 0], [153, 153]]"）
//  - vh/vw/auto_logo 与原版 core/jinja2renders.py 逐行对齐

import 'dart:io';

/// Jinja Undefined 的最小模拟
class Undefined {
  const Undefined();
  @override
  String toString() => '';
}

const undefined = Undefined();

class TemplateError implements Exception {
  TemplateError(this.message, [this.pos]);
  final String message;
  final int? pos;

  @override
  String toString() =>
      'TemplateError: $message${pos != null ? ' @ $pos' : ''}';
}

/// 求值环境
class Env {
  Env({required this.vars, required this.logosDirPath});

  /// exif / file_path / file_dir / filename
  final Map<String, Object?> vars;

  /// auto_logo 扫描的 Logo 目录（绝对路径，正斜杠）
  final String logosDirPath;
}

// ============================ 词法 ============================

enum _T {
  ident,
  intLit,
  floatLit,
  strLit,
  lparen,
  rparen,
  lbracket,
  rbracket,
  comma,
  dot,
  pipe,
  colon,
  minus,
  eof,
}

class _Tok {
  _Tok(this.type, this.pos, [this.text, this.numValue]);

  final _T type;
  final int pos;
  final String? text;
  final num? numValue;
}

List<_Tok> _lex(String src) {
  final toks = <_Tok>[];
  var i = 0;
  while (i < src.length) {
    final c = src[i];
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      i++;
      continue;
    }
    switch (c) {
      case '(':
        toks.add(_Tok(_T.lparen, i));
        i++;
        continue;
      case ')':
        toks.add(_Tok(_T.rparen, i));
        i++;
        continue;
      case '[':
        toks.add(_Tok(_T.lbracket, i));
        i++;
        continue;
      case ']':
        toks.add(_Tok(_T.rbracket, i));
        i++;
        continue;
      case ',':
        toks.add(_Tok(_T.comma, i));
        i++;
        continue;
      case '.':
        toks.add(_Tok(_T.dot, i));
        i++;
        continue;
      case '|':
        toks.add(_Tok(_T.pipe, i));
        i++;
        continue;
      case ':':
        toks.add(_Tok(_T.colon, i));
        i++;
        continue;
      case '-':
        toks.add(_Tok(_T.minus, i));
        i++;
        continue;
    }
    if (c == "'" || c == '"') {
      final quote = c;
      final buf = StringBuffer();
      i++;
      while (i < src.length && src[i] != quote) {
        if (src[i] == r'\\') {
          i++;
          if (i >= src.length) throw TemplateError('未终止的转义', i);
          switch (src[i]) {
            case r'\':
              buf.write(r'\');
            case "'":
              buf.write("'");
            case '"':
              buf.write('"');
            case 'n':
              buf.write('\n');
            case 't':
              buf.write('\t');
            case 'r':
              buf.write('\r');
            default:
              throw TemplateError('不支持的转义 \\${src[i]}', i);
          }
        } else {
          buf.write(src[i]);
        }
        i++;
      }
      if (i >= src.length) throw TemplateError('未终止的字符串', i);
      i++; // closing quote
      toks.add(_Tok(_T.strLit, i, buf.toString()));
      continue;
    }
    if (RegExp(r'[0-9]').hasMatch(c)) {
      var j = i;
      while (j < src.length && RegExp(r'[0-9]').hasMatch(src[j])) {
        j++;
      }
      if (j < src.length && src[j] == '.' && j + 1 < src.length &&
          RegExp(r'[0-9]').hasMatch(src[j + 1])) {
        j++;
        while (j < src.length && RegExp(r'[0-9]').hasMatch(src[j])) {
          j++;
        }
        toks.add(_Tok(_T.floatLit, i, null,
            double.parse(src.substring(i, j))));
      } else {
        final text = src.substring(i, j);
        final v = int.tryParse(text);
        if (v == null) {
          throw TemplateError('整数溢出: $text', i);
        }
        toks.add(_Tok(_T.intLit, i, null, v));
      }
      i = j;
      continue;
    }
    if (RegExp(r'[A-Za-z_]').hasMatch(c)) {
      var j = i;
      while (j < src.length && RegExp(r'[A-Za-z0-9_]').hasMatch(src[j])) {
        j++;
      }
      toks.add(_Tok(_T.ident, i, src.substring(i, j)));
      i = j;
      continue;
    }
    throw TemplateError('意外的字符 "$c"', i);
  }
  toks.add(_Tok(_T.eof, i));
  return toks;
}

// ============================ AST ============================

sealed class _Expr {}

class _Lit extends _Expr {
  _Lit(this.value);
  final Object? value;
}

class _Var extends _Expr {
  _Var(this.parts);
  final List<String> parts;
}

class _Call extends _Expr {
  _Call(this.name, this.args);
  final String name;
  final List<_Expr> args;
}

class _Method extends _Expr {
  _Method(this.target, this.name, this.args);
  final _Expr target;
  final String name;
  final List<_Expr> args;
}

class _Attr extends _Expr {
  _Attr(this.target, this.name);
  final _Expr target;
  final String name;
}

class _Index extends _Expr {
  _Index(this.target, this.index);
  final _Expr target;
  final _Expr index;
}

class _Slice extends _Expr {
  _Slice(this.target, this.start, this.end);
  final _Expr target;
  final _Expr? start;
  final _Expr? end;
}

class _Filter extends _Expr {
  _Filter(this.target, this.name, this.args);
  final _Expr target;
  final String name;
  final List<_Expr> args;
}

class _ListLit extends _Expr {
  _ListLit(this.items);
  final List<_Expr> items;
}

class _Or extends _Expr {
  _Or(this.left, this.right);
  final _Expr left;
  final _Expr right;
}

class _Neg extends _Expr {
  _Neg(this.operand);
  final _Expr operand;
}

// ============================ 语法 ============================

class _Parser {
  _Parser(this.toks);

  final List<_Tok> toks;
  int p = 0;
  int _depth = 0;

  _Tok get cur => toks[p];

  _Tok _eat(_T t) {
    if (cur.type != t) {
      throw TemplateError('期望 $t，得到 ${cur.type}', cur.pos);
    }
    return toks[p++];
  }

  bool _is(_T t) => cur.type == t;

  bool _isKw(String kw) =>
      cur.type == _T.ident && cur.text == kw;

  _Expr parse() {
    final e = _parseOr();
    if (!_is(_T.eof)) {
      throw TemplateError('表达式后有多余内容', cur.pos);
    }
    return e;
  }

  // or_expr := postfix ("or" postfix)*
  // （入口计数 = 嵌套深度，对齐 02 §9 求值器深度 ≤ 32）
  _Expr _parseOr() {
    _depth++;
    if (_depth > 32) throw TemplateError('表达式嵌套深度 > 32');
    var left = _parsePostfix();
    while (_isKw('or')) {
      p++;
      final right = _parsePostfix();
      left = _Or(left, right);
    }
    _depth--;
    return left;
  }

  // postfix := primary { "." method "(" args ")" | "." attr
  //                     | "[" index/slice "]" | "|" filter ["(" args ")"] }
  _Expr _parsePostfix() {
    var e = _parsePrimary();
    loop:
    while (true) {
      switch (cur.type) {
        case _T.dot:
          p++;
          final nameTok = _eat(_T.ident);
          if (_is(_T.lparen)) {
            p++;
            final args = _parseArgs();
            e = _Method(e, nameTok.text!, args);
          } else {
            e = _Attr(e, nameTok.text!);
          }
        case _T.lbracket:
          p++;
          if (_is(_T.colon)) {
            p++;
            final end = _is(_T.rbracket) ? null : _parseOr();
            _eat(_T.rbracket);
            e = _Slice(e, null, end);
          } else {
            var start = _parseOr();
            if (_is(_T.colon)) {
              p++;
              final end = _is(_T.rbracket) ? null : _parseOr();
              _eat(_T.rbracket);
              e = _Slice(e, start, end);
            } else {
              _eat(_T.rbracket);
              e = _Index(e, start);
            }
          }
        case _T.pipe:
          p++;
          final nameTok = _eat(_T.ident);
          var args = <_Expr>[];
          if (_is(_T.lparen)) {
            p++;
            args = _parseArgs();
          }
          e = _Filter(e, nameTok.text!, args);
        default:
          break loop;
      }
    }
    return e;
  }

  List<_Expr> _parseArgs() {
    final args = <_Expr>[];
    if (_is(_T.rparen)) {
      p++;
      return args;
    }
    while (true) {
      args.add(_parseOr());
      if (_is(_T.comma)) {
        p++;
        continue;
      }
      _eat(_T.rparen);
      return args;
    }
  }

  _Expr _parsePrimary() {
    switch (cur.type) {
      case _T.intLit:
        final v = cur.numValue!;
        p++;
        return _Lit(v);
      case _T.floatLit:
        final v = cur.numValue!;
        p++;
        return _Lit(v);
      case _T.strLit:
        final v = cur.text!;
        p++;
        return _Lit(v);
      case _T.minus:
        p++;
        final inner = _parsePrimary();
        return _Neg(inner);
      case _T.lparen:
        p++;
        final e = _parseOr();
        _eat(_T.rparen);
        return e;
      case _T.lbracket:
        p++;
        final items = <_Expr>[];
        if (_is(_T.rbracket)) {
          p++;
          return _ListLit(items);
        }
        while (true) {
          items.add(_parseOr());
          if (_is(_T.comma)) {
            p++;
            continue;
          }
          _eat(_T.rbracket);
          return _ListLit(items);
        }
      case _T.ident:
        final name = cur.text!;
        p++;
        if (_is(_T.lparen)) {
          p++;
          final args = _parseArgs();
          return _Call(name, args);
        }
        if (name == 'true') return _Lit(true);
        if (name == 'false') return _Lit(false);
        if (name == 'none' || name == 'None') return _Lit(null);
        return _Var([name]);
      default:
        throw TemplateError('意外的 token ${cur.type}', cur.pos);
    }
  }
}

// ============================ 求值 ============================

const _callWhitelist = {'vh', 'vw', 'auto_logo'};
const _methodWhitelist = {
  'replace', 'split', 'rsplit', 'partition', 'strip', 'lstrip', 'rstrip',
  'lower', 'upper', 'startswith', 'endswith', 'title',
};
const _filterWhitelist = {
  'default', 'replace', 'min', 'max', 'upper', 'lower', 'trim', 'length',
  'join', 'first', 'last', 'int', 'float', 'string', 'list',
};

/// Python 真值规则
bool truthy(Object? v) {
  if (v == null || v is Undefined || v == false) return false;
  if (v == true) return true;
  if (v is num) return v != 0;
  if (v is String) return v.isNotEmpty; // 注意 Python 中 "0" 为真
  if (v is List) return v.isNotEmpty;
  if (v is Map) return v.isNotEmpty;
  return true;
}

/// Jinja 渲染为字符串（None/Undefined → ''）
String jinjaStr(Object? v) {
  if (v == null || v is Undefined) return '';
  if (v is bool) return v ? 'True' : 'False';
  if (v is int) return v.toString();
  if (v is double) return v.toString();
  if (v is String) return v;
  if (v is List) return '[${v.map(pyRepr).join(', ')}]';
  if (v is Map) {
    return '{${v.entries.map((e) => '${pyRepr(e.key)}: ${pyRepr(e.value)}').join(', ')}}';
  }
  return v.toString();
}

/// Python repr（字符串单引号；用于列表/字典渲染）
String pyRepr(Object? v) {
  if (v is String) {
    final esc = v.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    return "'$esc'";
  }
  return jinjaStr(v);
}

Object? evalExpr(_Expr e, Env env) {
  switch (e) {
    case _Lit(:var value):
      return value;
    case _Or():
      final l = evalExpr(e.left, env);
      return truthy(l) ? l : evalExpr(e.right, env);
    case _Neg():
      final v = evalExpr(e.operand, env);
      if (v is num) return -v;
      throw TemplateError('一元 - 用于非数字');
    case _Var(:var parts):
      var cur = env.vars[parts[0]];
      if (cur == null) return undefined;
      for (final part in parts.skip(1)) {
        if (cur is Map && cur.containsKey(part)) {
          cur = cur[part];
        } else {
          return undefined;
        }
      }
      return cur;
    case _Call(:var name, :var args):
      if (!_callWhitelist.contains(name)) {
        throw TemplateError('未知函数 "$name"');
      }
      final vals = [for (final a in args) evalExpr(a, env)];
      return switch (name) {
        'vh' => _vh(vals, env, height: true),
        'vw' => _vh(vals, env, height: false),
        'auto_logo' => _autoLogo(vals, env),
        _ => throw TemplateError('未知函数 "$name"'),
      };
    case _Method(:var target, :var name, :var args):
      if (!_methodWhitelist.contains(name)) {
        throw TemplateError('未知方法 ".$name"');
      }
      final recv = evalExpr(target, env);
      final vals = [for (final a in args) evalExpr(a, env)];
      return _method(recv, name, vals);
    case _Attr(:var target, :var name):
      final t = evalExpr(target, env);
      if (t is Map && t.containsKey(name)) return t[name];
      return undefined;
    case _Index(:var target, :var index):
      final t = evalExpr(target, env);
      final i = evalExpr(index, env);
      if (i is! int) throw TemplateError('索引必须是整数');
      if (t is List) {
        final idx = i < 0 ? t.length + i : i;
        if (idx < 0 || idx >= t.length) throw TemplateError('索引越界 $i');
        return t[idx];
      }
      if (t is String) {
        final idx = i < 0 ? t.length + i : i;
        if (idx < 0 || idx >= t.length) throw TemplateError('索引越界 $i');
        return t[idx];
      }
      throw TemplateError('对 ${t.runtimeType} 取索引');
    case _Slice(:var target, :var start, :var end):
      final t = evalExpr(target, env);
      final s = start == null ? null : evalExpr(start, env);
      final en = end == null ? null : evalExpr(end, env);
      if (s != null && s is! int) throw TemplateError('切片起点非整数');
      if (en != null && en is! int) throw TemplateError('切片终点非整数');
      return _slice(t, s as int?, en as int?);
    case _Filter(:var target, :var name, :var args):
      if (!_filterWhitelist.contains(name)) {
        throw TemplateError('未知过滤器 "|$name"');
      }
      final v = evalExpr(target, env);
      final vals = [for (final a in args) evalExpr(a, env)];
      return _filter(v, name, vals);
    case _ListLit(:var items):
      return [for (final i in items) evalExpr(i, env)];
  }
}

Object? _vh(List<Object?> vals, Env env, {required bool height}) {
  if (vals.length != 1) {
    throw TemplateError('vh/vw 恰需 1 个参数');
  }
  final percent = _pyNum(vals[0]);
  final exif = env.vars['exif'];
  final dim = _pyInt(
      exif is Map ? exif[height ? 'ImageHeight' : 'ImageWidth'] : 0);
  return (dim * percent / 100).truncate();
}

/// Python int()：int → 原样；str → int 解析（失败则 float 截断）
int _pyInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.truncate();
  if (v is String) {
    final i = int.tryParse(v.trim());
    if (i != null) return i;
    final d = double.tryParse(v.trim());
    if (d != null) return d.truncate();
  }
  throw TemplateError('int() 无法转换 $v');
}

num _pyNum(Object? v) {
  if (v is num) return v;
  if (v is String) {
    final i = int.tryParse(v.trim());
    if (i != null) return i;
    final d = double.tryParse(v.trim());
    if (d != null) return d;
  }
  throw TemplateError('无法作为数字: $v');
}

/// 原版 auto_logo：brand 小写子串匹配 Logo 文件名 stem
Object? _autoLogo(List<Object?> vals, Env env) {
  if (vals.length > 1) throw TemplateError('auto_logo 至多 1 个参数');
  final brandArg = vals.isEmpty ? null : vals[0];
  String brand;
  if (brandArg != null && brandArg is! Undefined && brandArg != '') {
    brand = brandArg.toString();
  } else {
    final exif = env.vars['exif'];
    final make = exif is Map ? exif['Make'] : null;
    brand = (make == null || make is Undefined) ? 'default' : make.toString();
  }
  brand = brand.toLowerCase();

  final dir = Directory(env.logosDirPath);
  final files = dir.listSync().whereType<File>().toList()
    ..sort((a, b) =>
        _base(a.path).toLowerCase().compareTo(_base(b.path).toLowerCase()));
  for (final f in files) {
    final path = f.path.replaceAll(r'\', '/');
    final name = path.substring(path.lastIndexOf('/') + 1);
    final dot = name.lastIndexOf('.');
    final stem = dot < 0 ? name : name.substring(0, dot);
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (const {'png', 'jpg', 'jpeg'}.contains(ext) &&
        brand.contains(stem.toLowerCase())) {
      return path;
    }
  }
  return null; // Python None → 渲染为 ''
}

String _base(String path) {
  final p = path.replaceAll(r'\', '/');
  return p.substring(p.lastIndexOf('/') + 1);
}

String _needStr(Object? v, String what) {
  if (v is String) return v;
  throw TemplateError('$what 需要字符串，得到 ${v.runtimeType}');
}

Object? _method(Object? recv, String name, List<Object?> vals) {
  switch (name) {
    case 'replace':
      final s = _needStr(recv, 'replace');
      final old = _needStr(vals[0], 'replace.old');
      final nw = _needStr(vals[1], 'replace.new');
      final count = vals.length > 2 ? vals[2] as int : -1;
      if (count < 0) return s.replaceAll(old, nw);
      var out = s;
      var n = count;
      while (n > 0 && out.contains(old)) {
        out = out.replaceFirst(old, nw);
        n--;
      }
      return out;
    case 'split':
      final s = _needStr(recv, 'split');
      return _split(s, vals, fromRight: false);
    case 'rsplit':
      final s = _needStr(recv, 'rsplit');
      return _split(s, vals, fromRight: true);
    case 'partition':
      final s = _needStr(recv, 'partition');
      final sep = _needStr(vals[0], 'partition.sep');
      final i = s.indexOf(sep);
      if (i < 0) return [s, '', ''];
      return [s.substring(0, i), sep, s.substring(i + sep.length)];
    case 'strip':
      final s = _needStr(recv, 'strip');
      return _strip(s, vals, left: true, right: true);
    case 'lstrip':
      final s = _needStr(recv, 'lstrip');
      return _strip(s, vals, left: true, right: false);
    case 'rstrip':
      final s = _needStr(recv, 'rstrip');
      return _strip(s, vals, left: false, right: true);
    case 'lower':
      return _needStr(recv, 'lower').toLowerCase();
    case 'upper':
      return _needStr(recv, 'upper').toUpperCase();
    case 'title':
      final s = _needStr(recv, 'title');
      final buf = StringBuffer();
      var prevAlpha = false;
      for (final c in s.runes) {
        final ch = String.fromCharCode(c);
        final alpha = RegExp(r'[A-Za-z]').hasMatch(ch);
        buf.write(alpha && !prevAlpha ? ch.toUpperCase() : ch.toLowerCase());
        prevAlpha = alpha;
      }
      return buf.toString();
    case 'startswith':
      return _needStr(recv, 'startswith')
          .startsWith(_needStr(vals[0], 'startswith.prefix'));
    case 'endswith':
      return _needStr(recv, 'endswith')
          .endsWith(_needStr(vals[0], 'endswith.prefix'));
    default:
      throw TemplateError('未知方法 .$name');
  }
}

List<String> _split(String s, List<Object?> vals, {required bool fromRight}) {
  final maxsplit = vals.length > 1 ? vals[1] as int : -1;
  final sep = vals.isEmpty || vals[0] == null || vals[0] is Undefined
      ? null
      : _needStr(vals[0], 'split.sep');
  if (sep == null) {
    // Python 默认按空白（连续折叠，去首尾）
    final parts = s.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (maxsplit < 0) return parts.toList();
    final head = parts.take(maxsplit).toList();
    final rest = parts.skip(maxsplit).join(' ');
    if (rest.isNotEmpty) head.add(rest);
    return head;
  }
  if (sep.isEmpty) throw TemplateError('split 空分隔符');
  if (maxsplit < 0) return s.split(sep);
  final parts = <String>[];
  var rest = s;
  var n = maxsplit;
  while (n > 0) {
    final i = fromRight ? rest.lastIndexOf(sep) : rest.indexOf(sep);
    if (i < 0) break;
    if (fromRight) {
      parts.insert(0, rest.substring(i + sep.length));
      rest = rest.substring(0, i);
    } else {
      parts.add(rest.substring(0, i));
      rest = rest.substring(i + sep.length);
    }
    n--;
  }
  parts.insert(fromRight ? 0 : parts.length, rest);
  return parts;
}

String _strip(String s, List<Object?> vals,
    {required bool left, required bool right}) {
  final chars = vals.isEmpty || vals[0] == null || vals[0] is Undefined
      ? null
      : _needStr(vals[0], 'strip.chars');
  if (chars == null) {
    var out = s;
    if (left) out = out.replaceFirst(RegExp(r'^\s+'), '');
    if (right) out = out.replaceFirst(RegExp(r'\s+$'), '');
    return out;
  }
  var start = 0;
  var end = s.length;
  if (left) {
    while (start < end && chars.contains(s[start])) {
      start++;
    }
  }
  if (right) {
    while (end > start && chars.contains(s[end - 1])) {
      end--;
    }
  }
  return s.substring(start, end);
}

Object? _slice(Object? t, int? start, int? end) {
  int clamp(int? v, int len, int def) {
    if (v == null) return def;
    var x = v < 0 ? len + v : v;
    if (x < 0) x = 0;
    if (x > len) x = len;
    return x;
  }

  if (t is String) {
    final s = clamp(start, t.length, 0);
    final e = clamp(end, t.length, t.length);
    return s <= e ? t.substring(s, e) : '';
  }
  if (t is List) {
    final s = clamp(start, t.length, 0);
    final e = clamp(end, t.length, t.length);
    return s <= e ? t.sublist(s, e) : <Object?>[];
  }
  throw TemplateError('对 ${t.runtimeType} 切片');
}

Object? _filter(Object? v, String name, List<Object?> vals) {
  switch (name) {
    case 'default':
      if (vals.isEmpty) throw TemplateError('default 需要参数');
      final d = vals[0];
      final boolean = vals.length > 1 && truthy(vals[1]);
      if (v is Undefined) return d;
      if (boolean && !truthy(v)) return d;
      return v;
    case 'replace':
      // 字符串化过滤器：Undefined → ''（对齐 Jinja soft_str）
      final s = jinjaStr(v);
      final old = jinjaStr(vals[0]);
      final nw = jinjaStr(vals[1]);
      return s.replaceAll(old, nw);
    case 'min':
    case 'max':
      final list = v;
      if (list is! List || list.isEmpty) {
        throw TemplateError('$name 需要非空列表');
      }
      final isMin = name == 'min';
      Object? best = list[0];
      for (final item in list.skip(1)) {
        final cmp = _pyCmp(item, best);
        if ((isMin && cmp < 0) || (!isMin && cmp > 0)) best = item;
      }
      return best;
    case 'upper':
      return jinjaStr(v).toUpperCase();
    case 'lower':
      return jinjaStr(v).toLowerCase();
    case 'trim':
      return jinjaStr(v).trim();
    case 'length':
      if (v is String) return v.length;
      if (v is List) return v.length;
      if (v is Map) return v.length;
      if (v is Undefined || v == null) return 0;
      throw TemplateError('length 不支持 ${v.runtimeType}');
    case 'join':
      final sep = vals.isEmpty ? '' : jinjaStr(vals[0]);
      if (v is List) {
        return v.map(jinjaStr).join(sep);
      }
      throw TemplateError('join 需要列表');
    case 'first':
      if (v is List) return v.isEmpty ? undefined : v.first;
      throw TemplateError('first 需要列表');
    case 'last':
      if (v is List) return v.isEmpty ? undefined : v.last;
      throw TemplateError('last 需要列表');
    case 'int':
      if (v is int) return v;
      try {
        return _pyInt(v);
      } on TemplateError {
        return vals.isEmpty ? 0 : vals[0];
      }
    case 'float':
      if (v is num) return v.toDouble();
      if (v is String) {
        final d = double.tryParse(v.trim());
        if (d != null) return d;
      }
      return vals.isEmpty ? 0.0 : _pyNum(vals[0]).toDouble();
    case 'string':
      return jinjaStr(v);
    case 'list':
      if (v is List) return v;
      if (v is String) return v.split('');
      throw TemplateError('list 不支持 ${v.runtimeType}');
    default:
      throw TemplateError('未知过滤器 "|$name"');
  }
}

int _pyCmp(Object? a, Object? b) {
  if (a is num && b is num) return a.compareTo(b);
  if (a is String && b is String) return a.compareTo(b);
  throw TemplateError('无法比较 ${a.runtimeType} 与 ${b.runtimeType}');
}

// ============================ 模板渲染 ============================

/// 渲染整段模板文本（先全部 {{ }} 求值，得到 JSON 文本）
/// 对齐 Jinja 默认 keep_trailing_newline=false：去掉模板末尾单个换行
String renderTemplate(String src, Env env) {
  final out = StringBuffer();
  var i = 0;
  while (i < src.length) {
    if (src[i] == '{' && i + 1 < src.length && src[i + 1] == '{') {
      var j = i + 2;
      String? quote;
      while (j < src.length) {
        final c = src[j];
        if (quote != null) {
          if (c == r'\') {
            j += 2;
            continue;
          }
          if (c == quote) quote = null;
        } else if (c == "'" || c == '"') {
          quote = c;
        } else if (c == '}' && j + 1 < src.length && src[j + 1] == '}') {
          break;
        }
        j++;
      }
      if (j >= src.length) throw TemplateError('未终止的 {{', i);
      final exprSrc = src.substring(i + 2, j);
      if (exprSrc.length > 1024) {
        throw TemplateError('表达式长度 ${exprSrc.length} > 1024', i);
      }
      final value = evalExpr(_Parser(_lex(exprSrc)).parse(), env);
      out.write(jinjaStr(value));
      i = j + 2;
    } else if (src[i] == '{' &&
        i + 1 < src.length &&
        (src[i + 1] == '%' || src[i + 1] == '#')) {
      throw TemplateError('不支持 Jinja 语句/注释块', i);
    } else {
      out.write(src[i]);
      i++;
    }
  }
  var result = out.toString();
  if (src.endsWith('\n')) result = _dropOneTrailingNewline(result);
  return result;
}

String _dropOneTrailingNewline(String s) {
  if (s.endsWith('\r\n')) return s.substring(0, s.length - 2);
  if (s.endsWith('\n') || s.endsWith('\r')) {
    return s.substring(0, s.length - 1);
  }
  return s;
}
