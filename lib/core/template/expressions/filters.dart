// 过滤器实现（Jinja2 语义，白名单见 evaluator.dart）。
// 字符串化过滤器（replace/upper/lower/trim）把 Undefined 按 '' 处理——
// 随后的 default 不再触发（S5 实测语义）。

import '../../errors.dart';
import 'value.dart';

Object? applyFilter(Object? v, String name, List<Object?> vals) {
  switch (name) {
    case 'default':
      if (vals.isEmpty) throw const TemplateError('default 需要参数');
      if (v is Undefined) return vals[0];
      final boolean = vals.length > 1 && truthy(vals[1]);
      if (boolean && !truthy(v)) return vals[0];
      return v;
    case 'replace':
      final s = jinjaStr(v);
      return s.replaceAll(jinjaStr(vals[0]), jinjaStr(vals[1]));
    case 'min':
    case 'max':
      return _minMax(v, name);
    case 'upper':
      return jinjaStr(v).toUpperCase();
    case 'lower':
      return jinjaStr(v).toLowerCase();
    case 'trim':
      return jinjaStr(v).trim();
    case 'length':
      return _length(v);
    case 'join':
      if (v is List) {
        final sep = vals.isEmpty ? '' : jinjaStr(vals[0]);
        return v.map(jinjaStr).join(sep);
      }
      throw const TemplateError('join 需要列表');
    case 'first':
      if (v is List) return v.isEmpty ? undefined : v.first;
      throw const TemplateError('first 需要列表');
    case 'last':
      if (v is List) return v.isEmpty ? undefined : v.last;
      throw const TemplateError('last 需要列表');
    case 'int':
      return _toInt(v, vals);
    case 'float':
      if (v is num) return v.toDouble();
      if (v is String) {
        final d = double.tryParse(v.trim());
        if (d != null) return d;
      }
      return vals.isEmpty ? 0.0 : _num(vals[0]).toDouble();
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

int _length(Object? v) {
  if (v is String) return v.length;
  if (v is List) return v.length;
  if (v is Map) return v.length;
  if (v is Undefined || v == null) return 0;
  throw TemplateError('length 不支持 ${v.runtimeType}');
}

Object? _minMax(Object? v, String name) {
  if (v is! List || v.isEmpty) {
    throw TemplateError('$name 需要非空列表');
  }
  final isMin = name == 'min';
  Object? best = v[0];
  for (final item in v.skip(1)) {
    final cmp = _cmp(item, best);
    if ((isMin && cmp < 0) || (!isMin && cmp > 0)) best = item;
  }
  return best;
}

int _cmp(Object? a, Object? b) {
  if (a is num && b is num) return a.compareTo(b);
  if (a is String && b is String) return a.compareTo(b);
  throw TemplateError('无法比较 ${a.runtimeType} 与 ${b.runtimeType}');
}

num _num(Object? v) {
  if (v is num) return v;
  if (v is String) {
    final i = int.tryParse(v.trim());
    if (i != null) return i;
    final d = double.tryParse(v.trim());
    if (d != null) return d;
  }
  throw TemplateError('无法作为数字: $v');
}

int _toInt(Object? v, List<Object?> vals) {
  if (v is int) return v;
  try {
    return _pyInt(v);
  } on TemplateError {
    return vals.isEmpty ? 0 : vals[0] as int;
  }
}

int _pyInt(Object? v) {
  if (v is num) return v.truncate();
  if (v is String) {
    final i = int.tryParse(v.trim());
    if (i != null) return i;
    final d = double.tryParse(v.trim());
    if (d != null) return d.truncate();
  }
  throw TemplateError('int() 无法转换 $v');
}
