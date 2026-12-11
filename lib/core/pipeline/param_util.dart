// 节点参数宽容转换（03 §1 原则 3：数值由处理器强制转换，"83" → 83）。
// getcolor 复刻 Pillow ImageColor 语义：名称 / #RGB / #RRGGBB / #RRGGBBAA /
// 元组字符串 "(232,141,52)" / "232,141,52"。

import 'dart:ui' show Color;

/// 取参数（无值返回 null）。
Object? param(ProcessorNodeFields f, String key) => f[key];

/// 节点字段访问的轻量别名（避免与 model 耦合，参数保持动态 Map）。
typedef ProcessorNodeFields = Map<String, Object?>;

int? getInt(Map<String, Object?> f, String key, [int? fallback]) {
  final v = f[key];
  if (v == null) return fallback;
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) {
    final i = int.tryParse(v.trim());
    if (i != null) return i;
    final d = double.tryParse(v.trim());
    if (d != null) return d.round();
  }
  return fallback;
}

double? getNum(Map<String, Object?> f, String key, [double? fallback]) {
  final v = f[key];
  if (v == null) return fallback;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? fallback;
  return fallback;
}

String? getStr(Map<String, Object?> f, String key, [String? fallback]) {
  final v = f[key];
  if (v == null) return fallback;
  if (v is String) return v;
  return v.toString();
}

bool? getBool(Map<String, Object?> f, String key, [bool? fallback]) {
  final v = f[key];
  if (v is bool) return v;
  if (v is String) {
    return switch (v.trim().toLowerCase()) {
      'true' => true,
      'false' => false,
      _ => fallback,
    };
  }
  if (v is num) return v != 0;
  return fallback;
}

/// 枚举：大小写不敏感，支持按名或值匹配（03 §2）。
T? getEnum<T extends Enum>(
  Map<String, Object?> f,
  String key,
  Iterable<T> values, [
  T? fallback,
]) {
  final raw = getStr(f, key);
  if (raw == null) return fallback;
  final needle = raw.trim().toLowerCase();
  for (final v in values) {
    if (v.name.toLowerCase() == needle) return v;
  }
  return fallback;
}

// ─────────────────────────── 颜色（Pillow ImageColor 语义） ───────────────────────────

const Map<String, int> _namedColors = {
  'black': 0xFF000000, 'white': 0xFFFFFFFF, 'red': 0xFFFF0000,
  'green': 0xFF00FF00, 'blue': 0xFF0000FF, 'yellow': 0xFFFFFF00,
  'cyan': 0xFF00FFFF, 'magenta': 0xFFFF00FF, 'orange': 0xFFFFA500,
  'purple': 0xFF800080, 'brown': 0xFFA52A2A, 'pink': 0xFFFFC0CB,
  'gray': 0xFF808080, 'grey': 0xFF808080, 'silver': 0xFFC0C0C0,
  'gold': 0xFFFFD700, 'transparent': 0x00000000,
};

/// 解析颜色；非法值抛 FormatException（渲染期转 TemplateError）。
Color parseColor(String raw) {
  final s = raw.trim();
  final named = _namedColors[s.toLowerCase()];
  if (named != null) return Color(named);
  if (s.startsWith('#')) {
    final hex = s.substring(1);
    switch (hex.length) {
      case 3:
        return _argb(
          0xFF,
          int.parse(hex.substring(0, 1), radix: 16) * 17,
          int.parse(hex.substring(1, 2), radix: 16) * 17,
          int.parse(hex.substring(2, 3), radix: 16) * 17,
        );
      case 6:
        return _argb(
          0xFF,
          int.parse(hex.substring(0, 2), radix: 16),
          int.parse(hex.substring(2, 4), radix: 16),
          int.parse(hex.substring(4, 6), radix: 16),
        );
      case 8:
        return Color(int.parse(hex, radix: 16));
    }
    throw FormatException('非法颜色: $raw');
  }
  final tuple = s.replaceAll(RegExp(r'[()\s]'), '');
  final parts = tuple.split(',');
  if (parts.length >= 3 && parts.length <= 4) {
    final r = int.tryParse(parts[0]);
    final g = int.tryParse(parts[1]);
    final b = int.tryParse(parts[2]);
    if (r == null || g == null || b == null) {
      throw FormatException('非法颜色元组: $raw');
    }
    final a = parts.length == 4 ? (int.tryParse(parts[3]) ?? 255) : 255;
    return _argb(a, r, g, b);
  }
  throw FormatException('无法解析颜色: $raw');
}

Color? getColor(Map<String, Object?> f, String key, [Color? fallback]) {
  final raw = getStr(f, key);
  if (raw == null || raw.isEmpty) return fallback;
  try {
    return parseColor(raw);
  } on FormatException {
    return fallback;
  }
}

Color _argb(int a, int r, int g, int b) =>
    Color((a << 24) | (r << 16) | (g << 8) | b);
