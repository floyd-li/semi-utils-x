// 字符串方法实现（Python 语义，白名单见 evaluator.dart）。
// partition → 三元组 [前, 分隔, 后]；split/rsplit 支持最大分割数。

import '../../errors.dart';
import 'value.dart';

Object? applyMethod(Object? recv, String name, List<Object?> vals) {
  switch (name) {
    case 'replace':
      return _replace(recv, vals);
    case 'split':
      return _split(recv, vals, fromRight: false);
    case 'rsplit':
      return _split(recv, vals, fromRight: true);
    case 'partition':
      return _partition(recv, vals);
    case 'strip':
      return _strip(recv, vals, left: true, right: true);
    case 'lstrip':
      return _strip(recv, vals, left: true, right: false);
    case 'rstrip':
      return _strip(recv, vals, left: false, right: true);
    case 'lower':
      return _needStr(recv, 'lower').toLowerCase();
    case 'upper':
      return _needStr(recv, 'upper').toUpperCase();
    case 'title':
      return _title(_needStr(recv, 'title'));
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

String _needStr(Object? v, String what) {
  if (v is String) return v;
  throw TemplateError('$what 需要字符串，得到 ${v.runtimeType}');
}

String _replace(Object? recv, List<Object?> vals) {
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
}

List<String> _split(Object? recv, List<Object?> vals,
    {required bool fromRight}) {
  final s = _needStr(recv, fromRight ? 'rsplit' : 'split');
  final maxsplit = vals.length > 1 ? vals[1] as int : -1;
  final sep = _sepOrNull(vals);
  if (sep == null) {
    // Python 默认按空白（连续折叠，去首尾）
    final parts =
        s.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (maxsplit < 0) return parts;
    return [
      ...parts.take(maxsplit),
      if (parts.length > maxsplit) parts.skip(maxsplit).join(' '),
    ];
  }
  if (sep.isEmpty) throw const TemplateError('split 空分隔符');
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

String? _sepOrNull(List<Object?> vals) {
  if (vals.isEmpty || vals[0] == null || vals[0] is Undefined) return null;
  return _needStr(vals[0], 'split.sep');
}

List<String> _partition(Object? recv, List<Object?> vals) {
  final s = _needStr(recv, 'partition');
  final sep = _needStr(vals[0], 'partition.sep');
  final i = s.indexOf(sep);
  if (i < 0) return [s, '', ''];
  return [s.substring(0, i), sep, s.substring(i + sep.length)];
}

String _strip(Object? recv, List<Object?> vals,
    {required bool left, required bool right}) {
  final s = _needStr(recv, 'strip');
  final chars = _sepOrNull(vals);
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

String _title(String s) {
  final buf = StringBuffer();
  var prevAlpha = false;
  for (final c in s.runes) {
    final ch = String.fromCharCode(c);
    final alpha = RegExp(r'[A-Za-z]').hasMatch(ch);
    buf.write(alpha && !prevAlpha ? ch.toUpperCase() : ch.toLowerCase());
    prevAlpha = alpha;
  }
  return buf.toString();
}
