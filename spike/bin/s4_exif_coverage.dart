// S4 · package:exif 覆盖验证：以真 exiftool 13.67 输出为权威真值
// 数据：fixtures/exif_samples/（7 品牌样片 + exiftool_gt.json）
// 判定：① 关键字段读取覆盖（exiftool 有 → package:exif 读到）
//       ② exiftool PrintConv 语义复刻（原始值 → 格式化输出与 exiftool 一致）
// 运行（cwd = spike/）：fvm dart run bin/s4_exif_coverage.dart
// 产出：W2 ExifNormalizer 的键映射表与格式化规则草稿（本文件 + spike/README）

import 'dart:convert';
import 'dart:io';

import 'package:exif/exif.dart';

/// exiftool 键名 → package:exif 键名候选（按序回退）
/// 键名差异发现（2026-12-10 实测）：
///  - FocalLengthIn35mmFormat（exiftool） ↔ FocalLengthIn35mmFilm（EXIF 规范/package:exif）
///  - ExifImageHeight（exiftool） ↔ ExifImageLength（package:exif）
///  - CreateDate（exiftool） ↔ DateTimeDigitized（EXIF 规范）
///  - ShutterSpeed（exiftool） ↔ ShutterSpeedValue（原始 APEX 标签）
const exifKeyMap = <String, List<String>>{
  'Make': ['Image Make'],
  'Model': ['Image Model'],
  'LensMake': ['EXIF LensMake'],
  'LensModel': ['EXIF LensModel'],
  'FocalLength': ['EXIF FocalLength'],
  'FocalLengthIn35mmFormat': ['EXIF FocalLengthIn35mmFilm'],
  'FNumber': ['EXIF FNumber'],
  'ApertureValue': ['EXIF ApertureValue'],
  'ExposureTime': ['EXIF ExposureTime'],
  'ShutterSpeed': ['EXIF ShutterSpeedValue'],
  'ISO': ['EXIF ISOSpeedRatings', 'EXIF PhotographicSensitivity'],
  'DateTimeOriginal': ['EXIF DateTimeOriginal'],
  'CreateDate': ['EXIF DateTimeDigitized'],
  'ExifImageWidth': ['EXIF ExifImageWidth', 'EXIF ImageWidth', 'Image ImageWidth'],
  'ExifImageHeight': ['EXIF ExifImageLength', 'EXIF ImageLength', 'Image ImageLength'],
  'ImageWidth': ['Image ImageWidth', 'EXIF ImageWidth', 'EXIF ExifImageWidth'],
  'ImageHeight': ['Image ImageLength', 'EXIF ImageLength', 'EXIF ExifImageLength'],
  'Orientation': ['Image Orientation'],
};

// 注：package:exif 把 IFD1（缩略图）的键加 `Thumbnail ` 前缀，天然与主图隔离；
// 上表候选链已覆盖三种厂商写法（IFD0 0x0100 / ExifIFD 0x0100 / ExifIFD 0xA002）。

const targetFields = [
  'Make', 'Model', 'LensModel', 'FocalLengthIn35mmFormat', 'FNumber',
  'ExposureTime', 'ShutterSpeed', 'ISO', 'DateTimeOriginal',
  'ImageWidth', 'ImageHeight',
];

// ==================== exiftool PrintConv 语义（S4 实现，W2 搬运） ====================

/// 解析 package:exif 的 printable：有理数 "71/10"、整数 "35"、已转换 "1/200"
double? parseRational(String s) {
  s = s.trim();
  final slash = s.indexOf('/');
  if (slash < 0) return double.tryParse(s);
  final n = double.tryParse(s.substring(0, slash));
  final d = double.tryParse(s.substring(slash + 1));
  if (n == null || d == null || d == 0) return null;
  return n / d;
}

/// FNumber：原始有理数 → "N.N"（exiftool %.1f）
String fmtNumber1(double v) => v.toStringAsFixed(1);

/// ApertureValue：APEX → f 数 = 2^(v/2) → "N.N"
String fmtApexAperture(double apex) => fmtNumber1(_pow2(apex / 2));

/// ShutterSpeedValue：APEX 时间 = 2^(-v)，再按曝光时间打印
String fmtApexShutter(double apex) => fmtExposureTime(_pow2(-apex));

/// ExposureTime：秒 → t < 0.25 时 "1/N"（N 四舍五入），否则 "N.N s"
String fmtExposureTime(double t) {
  if (t > 0 && t < 0.25) {
    final n = (1 / t).round();
    return '1/$n';
  }
  return '${t.toStringAsFixed(1)} s';
}

/// FocalLengthIn35mmFormat：int → "N mm"
String fmtMmInt(num v) => '$v mm';

/// FocalLength：有理数 → "N.N mm"（exiftool %.1f）
String fmtMm1(double v) => '${v.toStringAsFixed(1)} mm';

/// DateTimeOriginal/CreateDate：'2019:09:16 20:36:36' → '2019-09-16 20:36:36'
/// （exiftool -d 重格式化；时区后缀为运行机器本地时区，模板只取 [:16]，此处产出本地无时区形式）
String fmtDate(String raw) {
  final s = raw.trim();
  if (s.length < 19) return s;
  final d = s.substring(0, 10).replaceAll(':', '-');
  return '$d ${s.substring(11, 19)}';
}

double _pow2(double x) {
  // 2^x = 2^int(x) × 2^frac(x)：整数部分用累乘（精确），分数部分 |frac|<1 泰勒级数收敛快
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

// ==================== 比较器 ====================

bool valuesEqual(String field, Object gt, String ours) {
  String gts = gt.toString();
  switch (field) {
    case 'FNumber':
    case 'ApertureValue':
      final a = double.tryParse(gts);
      final b = double.tryParse(ours);
      return a != null && b != null && (a - b).abs() < 0.05;
    case 'ISO':
    case 'ExifImageWidth':
    case 'ExifImageHeight':
      final a = num.tryParse(gts);
      final b = num.tryParse(ours);
      return a != null && b != null && a == b;
    case 'ExposureTime':
    case 'ShutterSpeed':
      return gts == ours;
    case 'FocalLength':
    case 'FocalLengthIn35mmFormat':
      final a = num.tryParse(gts.replaceAll(' mm', ''));
      final b = num.tryParse(ours.replaceAll(' mm', ''));
      if (a == null || b == null) return gts == ours;
      if ((a - b).abs() > 0.05) return false;
      // 单位必须一致（exiftool 文本带 mm）
      return gts.contains('mm') == ours.contains('mm');
    case 'DateTimeOriginal':
    case 'CreateDate':
      final g = gts.length >= 19 ? gts.substring(0, 19) : gts;
      return g == ours;
    default:
      return gts == ours;
  }
}

String? formatField(String field, String raw) {
  switch (field) {
    case 'FNumber':
      final v = parseRational(raw);
      return v == null ? null : fmtNumber1(v);
    case 'ApertureValue':
      final v = parseRational(raw);
      return v == null ? null : fmtApexAperture(v);
    case 'ExposureTime':
      final v = parseRational(raw);
      return v == null ? null : fmtExposureTime(v);
    case 'ShutterSpeed':
      final v = parseRational(raw);
      return v == null ? null : fmtApexShutter(v);
    case 'FocalLength':
      final v = parseRational(raw);
      return v == null ? null : fmtMm1(v);
    case 'FocalLengthIn35mmFormat':
      final v = num.tryParse(raw.trim()) ?? parseRational(raw);
      return v == null ? null : fmtMmInt(v);
    case 'ISO':
      return raw.trim();
    case 'DateTimeOriginal':
    case 'CreateDate':
      return fmtDate(raw);
    case 'ExifImageWidth':
    case 'ExifImageHeight':
      return raw.trim();
    default:
      return raw;
  }
}

// ==================== JPEG SOF 尺寸解析（W2 同款：EXIF 无尺寸时的兜底） ====================

/// 扫描 JPEG markers，返回 SOF0/1/2 的 (width, height)。
/// exiftool 的 ImageWidth 对无 EXIF 尺寸标签的文件（iPhone/富士/DJI 等）
/// 就是从 JPEG 位流 SOF 解析的（[File] 组），此处复刻同一语义。
(int, int)? readJpegSofSize(List<int> bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final marker = bytes[i + 1];
    if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD9)) {
      i += 2;
      continue;
    }
    final len = (bytes[i + 2] << 8) | bytes[i + 3];
    if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
      if (i + 9 < bytes.length) {
        final h = (bytes[i + 5] << 8) | bytes[i + 6];
        final w = (bytes[i + 7] << 8) | bytes[i + 8];
        return (w, h);
      }
      return null;
    }
    i += 2 + len;
  }
  return null;
}

// ==================== 主流程 ====================

Future<void> main() async {
  final manifest =
      jsonDecode(File('fixtures/exif_samples/manifest.json').readAsStringSync(encoding: utf8)) as List;
  final gtAll = jsonDecode(
          File('fixtures/exif_samples/exiftool_gt.json').readAsStringSync(encoding: utf8))
      as Map<String, dynamic>;

  var readTotal = 0; // exiftool 有 → package:exif 读到
  var fmtTotal = 0; // 格式化一致
  var gtTotal = 0;

  for (final m in manifest) {
    final brand = m['brand'] as String;
    final gt = gtAll[brand] as Map<String, dynamic>;
    final bytes =
        await File('fixtures/exif_samples/${m['file']}').readAsBytes();
    final tags = await readExifFromBytes(bytes);

    print('[$brand]');
    for (final f in targetFields) {
      final hasGt = gt.containsKey(f);
      var status = '';
      if (!hasGt) {
        status = 'absent-at-source';
      } else {
        gtTotal++;
        // 尺寸字段：EXIF 标签链 → SOF 兜底（exiftool 的 [File] 组语义）
        if (f == 'ImageWidth' || f == 'ImageHeight') {
          String? raw;
          var src = '';
          for (final c in exifKeyMap[f]!) {
            final t = tags[c];
            if (t != null && t.printable.trim().isNotEmpty) {
              raw = t.printable;
              src = c;
              break;
            }
          }
          if (raw == null) {
            final sof = readJpegSofSize(bytes);
            if (sof != null) {
              raw = f == 'ImageWidth' ? '${sof.$1}' : '${sof.$2}';
              src = 'SOF';
            }
          }
          if (raw == null) {
            status = 'MISS(pkg 未读到)';
          } else {
            readTotal++;
            final fmt = formatField(f, raw);
            if (fmt != null && valuesEqual(f, gt[f]!, fmt)) {
              fmtTotal++;
              status = 'ok    ${_sh(gt[f].toString(), 24)} ≡ $fmt  [$src]';
            } else {
              status = 'DIFF  gt=${_sh(gt[f].toString(), 24)} ours=$fmt (raw=${_sh(raw, 14)})';
            }
          }
        } else {
          final candidates = exifKeyMap[f]!;
          String? raw;
          for (final c in candidates) {
            final t = tags[c];
            if (t != null && t.printable.trim().isNotEmpty) {
              raw = t.printable;
              break;
            }
          }
          if (raw == null) {
            status = 'MISS(pkg 未读到)';
          } else {
            readTotal++;
            final fmt = formatField(f, raw);
            if (fmt != null && valuesEqual(f, gt[f]!, fmt)) {
              fmtTotal++;
              status = 'ok    ${_sh(gt[f].toString(), 24)} ≡ $fmt';
            } else {
              status = 'DIFF  gt=${_sh(gt[f].toString(), 24)} ours=$fmt (raw=${_sh(raw, 14)})';
            }
          }
        }
      }
      print('  ${f.padRight(26)} $status');
    }
  }

  print('----');
  print('源中存在字段数      : $gtTotal');
  print('package:exif 读取率 : $readTotal / $gtTotal');
  print('格式化一致率        : $fmtTotal / $gtTotal');
  exit(fmtTotal == gtTotal && readTotal == gtTotal ? 0 : 1);
}

String _sh(String s, int n) =>
    s.length <= n ? s : '${s.substring(0, n - 1)}…';
