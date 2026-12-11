// ExifReader/ExifNormalizer 集成测试（W2 出口：样片单元测试）。
// 口径 = M0 S4：7 品牌真实样片 × 真 exiftool 13.67 真值，
// gt 中存在的字段必须读取且格式化一致（72/72）。
// 样片不入库（体积）：缺失时跳过——本地验收命令见文件头。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/exif/exif_reader.dart';

void main() {
  final samplesDir = Directory('spike/fixtures/exif_samples');
  final manifestFile = File('fixtures/exif/manifest.json');
  final gtFile = File('fixtures/exif/exiftool_gt.json');
  final hasSamples =
      samplesDir.existsSync() && manifestFile.existsSync() && gtFile.existsSync();

  test('夹具就绪说明', () {
    // ignore: avoid_print
    print(hasSamples
        ? '样片与真值就绪，执行 S4 口径对比'
        : '跳过（样片不在库中）：本地跑 spike/python/s4_fetch_samples.py 后复验');
  });

  if (!hasSamples) return;

  final manifest = (jsonDecode(manifestFile.readAsStringSync(encoding: utf8))
          as List)
      .cast<Map<String, dynamic>>();
  final gtAll = jsonDecode(gtFile.readAsStringSync(encoding: utf8))
      as Map<String, dynamic>;
  const reader = ExifReader();

  var gtTotal = 0;
  var matchTotal = 0;

  for (final m in manifest) {
    final brand = m['brand'] as String;
    final gt = gtAll[brand] as Map<String, dynamic>;
    group(brand, () {
      test('归一化字段与 exiftool 一致', () async {
        final bytes =
          await File('spike/fixtures/exif_samples/${m['file']}')
              .readAsBytes();
        final result = await reader.readJpeg(bytes);

        final diffs = <String>[];
        // S4 口径对比键集（模板实际消费 + 我们输出的附加键）；
        // ExifImageWidth/Height 为别名键不进分母（android gt 含 IFD1 缩略图怪值）
        const compareKeys = {
          'Make', 'Model', 'LensMake', 'LensModel', 'FocalLength',
          'FocalLengthIn35mmFormat', 'FNumber', 'ApertureValue',
          'ExposureTime', 'ShutterSpeed', 'ISO', 'DateTimeOriginal',
          'CreateDate', 'ModifyDate', 'ImageWidth', 'ImageHeight',
        };
        for (final entry in gt.entries) {
          if (!compareKeys.contains(entry.key)) continue;
          gtTotal++;
          final key = entry.key;
          final expected = entry.value.toString();
          final ours = result[key];
          if (ours == null) {
            diffs.add('$key: gt=$expected ours=(缺失)');
            continue;
          }
          if (!_equal(key, expected, ours)) {
            diffs.add('$key: gt=$expected ours=$ours');
          } else {
            matchTotal++;
          }
        }
        // 附加信息：计算兜底产生的 gt 外字段
        final extra = result.keys
            .where((k) => !gt.containsKey(k) && k != 'CameraModelName')
            .toList();
        if (extra.isNotEmpty) {
          // ignore: avoid_print
          print('  [$brand] 兜底/附加字段: ${extra.map((k) => '$k=${result[k]}').join(', ')}');
        }
        expect(diffs, isEmpty, reason: '字段差异:\n  ${diffs.join('\n  ')}');
      });
    });
  }

  tearDownAll(() {
    // ignore: avoid_print
    print('S4 口径汇总: $matchTotal / $gtTotal 字段一致');
    expect(matchTotal, gtTotal, reason: '存在字段必须全部一致');
  });
}

/// 字段级等价（S4 的 valuesEqual 语义）。
bool _equal(String key, String expected, String ours) {
  switch (key) {
    case 'FNumber':
    case 'ApertureValue':
      final a = double.tryParse(expected);
      final b = double.tryParse(ours);
      return a != null && b != null && (a - b).abs() < 0.05;
    case 'FocalLength':
    case 'FocalLengthIn35mmFormat':
      final a = num.tryParse(expected.replaceAll(' mm', ''));
      final b = num.tryParse(ours.replaceAll(' mm', ''));
      if (a == null || b == null) return expected == ours;
      if ((a - b).abs() > 0.05) return false;
      return expected.contains('mm') == ours.contains('mm');
    case 'DateTimeOriginal':
    case 'CreateDate':
    case 'ModifyDate':
      final g = expected.length >= 19 ? expected.substring(0, 19) : expected;
      return g == ours;
    case 'ISO':
    case 'ImageWidth':
    case 'ImageHeight':
      final a = num.tryParse(expected);
      final b = num.tryParse(ours);
      return a != null && b != null && a == b;
    default:
      return expected == ours;
  }
}
