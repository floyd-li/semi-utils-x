// 表达式求值：白名单方法/过滤器/函数（03 §3.2、02 §9）。
// 语义与 Jinja2 对齐（S5 逐字节验证）：
//  - or 返回第一个真值操作数（Python 真值）
//  - default 仅对 Undefined 生效（第二参 true 时对假值生效）
//  - 字符串化过滤器把 Undefined 按 '' 处理
//  - 方法/过滤器/函数白名单外的调用一律 TemplateError

import '../../errors.dart';
import 'env.dart';
import 'filters.dart';
import 'methods.dart';
import 'parser.dart';
import 'value.dart';

const _callWhitelist = {'vh', 'vw', 'auto_logo'};
const _methodWhitelist = {
  'replace', 'split', 'rsplit', 'partition', 'strip', 'lstrip', 'rstrip',
  'lower', 'upper', 'startswith', 'endswith', 'title',
};
const _filterWhitelist = {
  'default', 'replace', 'min', 'max', 'upper', 'lower', 'trim', 'length',
  'join', 'first', 'last', 'int', 'float', 'string', 'list',
};

Object? evalExpr(Expr e, ExpressionEnv env) {
  switch (e) {
    case Lit(:final value):
      return value;
    case OrExpr():
      final l = evalExpr(e.left, env);
      return truthy(l) ? l : evalExpr(e.right, env);
    case Negate():
      final v = evalExpr(e.operand, env);
      if (v is num) return -v;
      throw const TemplateError('一元 - 用于非数字');
    case VarPath(:final parts):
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
    case Call(:final name, :final args):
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
    case MethodCall(:final target, :final name, :final args):
      if (!_methodWhitelist.contains(name)) {
        throw TemplateError('未知方法 ".$name"');
      }
      final recv = evalExpr(target, env);
      final vals = [for (final a in args) evalExpr(a, env)];
      return applyMethod(recv, name, vals);
    case AttrAccess(:final target, :final name):
      final t = evalExpr(target, env);
      if (t is Map && t.containsKey(name)) return t[name];
      return undefined;
    case IndexAccess(:final target, :final index):
      final t = evalExpr(target, env);
      final i = evalExpr(index, env);
      if (i is! int) throw const TemplateError('索引必须是整数');
      if (t is List) return _listIndex(t, i);
      if (t is String) return _stringIndex(t, i);
      throw TemplateError('对 ${t.runtimeType} 取索引');
    case SliceAccess(:final target, :final start, :final end):
      final t = evalExpr(target, env);
      final s = start == null ? null : evalExpr(start, env);
      final en = end == null ? null : evalExpr(end, env);
      if (s != null && s is! int) {
        throw const TemplateError('切片起点非整数');
      }
      if (en != null && en is! int) {
        throw const TemplateError('切片终点非整数');
      }
      return _slice(t, s as int?, en as int?);
    case FilterApply(:final target, :final name, :final args):
      if (!_filterWhitelist.contains(name)) {
        throw TemplateError('未知过滤器 "|$name"');
      }
      final v = evalExpr(target, env);
      final vals = [for (final a in args) evalExpr(a, env)];
      return applyFilter(v, name, vals);
    case ListLit(:final items):
      return [for (final i in items) evalExpr(i, env)];
  }
}

Object? _listIndex(List<Object?> t, int i) {
  final idx = i < 0 ? t.length + i : i;
  if (idx < 0 || idx >= t.length) {
    throw TemplateError('索引越界 $i');
  }
  return t[idx];
}

String _stringIndex(String t, int i) {
  final idx = i < 0 ? t.length + i : i;
  if (idx < 0 || idx >= t.length) {
    throw TemplateError('索引越界 $i');
  }
  return t[idx];
}

Object? _vh(List<Object?> vals, ExpressionEnv env, {required bool height}) {
  if (vals.length != 1) {
    throw const TemplateError('vh/vw 恰需 1 个参数');
  }
  final percent = _pyNum(vals[0]);
  final exif = env.vars['exif'];
  final dim = _pyInt(
      exif is Map ? exif[height ? 'ImageHeight' : 'ImageWidth'] : 0);
  return (dim * percent / 100).truncate();
}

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

/// 原版 auto_logo 语义：brand（默认 exif.Make）小写子串匹配 Logo 名。
/// Logo 清单来自 Env 注入（求值器不做文件 I/O，S7 定稿）。
Object? _autoLogo(List<Object?> vals, ExpressionEnv env) {
  if (vals.length > 1) throw const TemplateError('auto_logo 至多 1 个参数');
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
  final logos = [...env.logos]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  for (final logo in logos) {
    if (brand.contains(logo.name.toLowerCase())) {
      return logo.path;
    }
  }
  return null; // 无匹配 → 渲染为空，槽位留空
}

/// Python 切片语义（负索引、越界钳制、start>end 为空）。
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
