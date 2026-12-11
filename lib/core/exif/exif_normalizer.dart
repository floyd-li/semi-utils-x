// EXIF 归一化：原始标签值 → exiftool 键名与 PrintConv 风格（03 §3.4）。
// 输出 `Map<String, String>` 直接供模板求值（ExpressionEnv.vars['exif']）。
// 格式化语义为 S4 实测（72/72 与真 exiftool 一致）：
//   FNumber → "2.8" · ApertureValue(APEX) → "7.1" · 快门 → "1/125"
//   FocalLength → "24.0 mm" · Focal35 → "35 mm" · 日期 → "2024-05-01 10:30:15"

import 'exif_tool_keys.dart';

typedef RawTagLookup = String? Function(String packageExifKey);

/// 从原始标签求值并格式化全部归一化字段。
///
/// [lookup] 以 package:exif 键查询原始 printable（如 "71/10"）；
/// [sofWidth]/[sofHeight] 为位流尺寸兜底（S4：iPhone/富士/DJI 无 EXIF 尺寸）。
Map<String, String> normalizeExif(
  RawTagLookup lookup, {
  int? sofWidth,
  int? sofHeight,
}) {
  final out = <String, String>{};

  for (final entry in exifKeyMap.entries) {
    final key = entry.key;
    if (key == 'ImageWidth' || key == 'ImageHeight') {
      // 尺寸走 EXIF 键链 → SOF 兜底（exiftool [File] 组语义）
      final value = _first(lookup, entry.value) ??
          (key == 'ImageWidth' ? sofWidth?.toString() : sofHeight?.toString());
      if (value != null && value.trim().isNotEmpty) {
        out[key] = value.trim();
      }
      continue;
    }
    final value = _first(lookup, entry.value);
    if (value == null || value.trim().isEmpty) continue;
    final formatted = _format(key, value.trim());
    if (formatted != null) out[key] = formatted;
  }

  // 派生：CameraModelName = Model（纯 Dart 侧；平台友好名 W6 通道补充）
  final model = out['Model'];
  if (model != null) out['CameraModelName'] = model;

  // 别名键（对齐原版 exiftool 文本输出键面）：0xA002 命中时输出
  // ExifImageWidth/ExifImageHeight。注意：exiftool -j 在跨 IFD 重复时可能
  // 报缩略图值（S4 实测三星样片 512）；本产品语义固定为主图尺寸。
  final exifW = lookup('EXIF ExifImageWidth');
  if (exifW != null && exifW.trim().isNotEmpty) {
    out['ExifImageWidth'] = out['ImageWidth'] ?? exifW.trim();
  }
  final exifH = lookup('EXIF ExifImageLength');
  if (exifH != null && exifH.trim().isNotEmpty) {
    out['ExifImageHeight'] = out['ImageHeight'] ?? exifH.trim();
  }

  return out;
}

String? _first(RawTagLookup lookup, List<String> keys) {
  for (final k in keys) {
    final v = lookup(k);
    if (v != null && v.trim().isNotEmpty) return v;
  }
  return null;
}

String? _format(String key, String raw) {
  switch (key) {
    case 'FNumber':
      final v = _rational(raw);
      return v?.toStringAsFixed(1);
    case 'ApertureValue':
      final v = _rational(raw);
      return _pow2((v ?? 0) / 2).toStringAsFixed(1);
    case 'ExposureTime':
      return _exposure(_rational(raw));
    case 'ShutterSpeed':
      return _exposure(_pow2(-(_rational(raw) ?? double.nan)));
    case 'FocalLength':
      final v = _rational(raw);
      return v == null ? null : '${v.toStringAsFixed(1)} mm';
    case 'FocalLengthIn35mmFormat':
      final v = _rational(raw);
      return v == null ? null : '$v mm';
    case 'DateTimeOriginal':
    case 'CreateDate':
    case 'ModifyDate':
      return _date(raw);
    default:
      return raw;
  }
}

/// "71/10" → 7.1；"35" → 35.0（package:exif 的原始有理数形态）。
double? _rational(String s) {
  final slash = s.indexOf('/');
  if (slash < 0) return double.tryParse(s);
  final n = double.tryParse(s.substring(0, slash));
  final d = double.tryParse(s.substring(slash + 1));
  if (n == null || d == null || d == 0) return null;
  return n / d;
}

/// exiftool 快门打印：t < 0.25 → "1/N"（N 四舍五入）；否则 "N.N s"。
String? _exposure(double? t) {
  if (t == null || t.isNaN || t <= 0) return null;
  if (t < 0.25) {
    final n = (1 / t).round();
    return n > 0 ? '1/$n' : null;
  }
  return '${t.toStringAsFixed(1)} s';
}

/// "2019:09:16 20:36:36" → "2019-09-16 20:36:36"（无时区；模板 [:16] 取到分钟）。
String? _date(String s) {
  if (s.length < 19) return s;
  final d = s.substring(0, 10).replaceAll(':', '-');
  return '$d ${s.substring(11, 19)}';
}

/// 2^x（整数部分累乘 + 分数部分泰勒，避免大指数精度崩塌——S4 教训）。
double _pow2(double x) {
  final e = x.floor();
  final frac = x - e;
  return _intPow2(e) * _exp(frac * 0.6931471805599453);
}

double _intPow2(int e) {
  var r = 1.0;
  var base = e >= 0 ? 2.0 : 0.5;
  var n = e.abs();
  while (n > 0) {
    if (n & 1 == 1) r *= base;
    base *= base;
    n >>= 1;
  }
  return r;
}

double _exp(double x) {
  var term = 1.0;
  var sum = 1.0;
  for (var i = 1; i <= 30; i++) {
    term *= x / i;
    sum += term;
  }
  return sum;
}
