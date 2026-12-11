// 表达式值与渲染语义（对齐 Jinja2，S5 逐字节验证、03 §3.3）。
// Undefined：渲染 ''、真值为假、default 捕获、字符串化过滤器按 '' 处理。

/// Jinja Undefined 的最小模拟（S5/S7 语义）。
class Undefined {
  const Undefined();

  @override
  String toString() => '';
}

const undefined = Undefined();

/// Python 真值规则（"0" 为真；空串/0/空列表/Undefined 为假）。
bool truthy(Object? v) {
  if (v == null || v is Undefined || v == false) return false;
  if (v == true) return true;
  if (v is num) return v != 0;
  if (v is String) return v.isNotEmpty;
  if (v is List) return v.isNotEmpty;
  if (v is Map) return v.isNotEmpty;
  return true;
}

/// Jinja 渲染为字符串（None/Undefined → ''；bool → 'True'/'False'）。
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

/// Python repr（字符串单引号；用于列表/字典渲染，如 offsets）。
String pyRepr(Object? v) {
  if (v is String) {
    final esc = v.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    return "'$esc'";
  }
  return jinjaStr(v);
}

/// 解析有理数字符串（"71/10" / "35" / "1/200"）。
double? parseRational(String s) {
  s = s.trim();
  final slash = s.indexOf('/');
  if (slash < 0) return double.tryParse(s);
  final n = double.tryParse(s.substring(0, slash));
  final d = double.tryParse(s.substring(slash + 1));
  if (n == null || d == null || d == 0) return null;
  return n / d;
}
