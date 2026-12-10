// S5 · 模板兼容对比：Dart 子集求值器 vs 原版 Jinja2 真值
// 运行（cwd = spike/）：
//   fvm dart run bin/s5_template_compat.dart
// 通过标准：7 模板 × 3 夹具 = 21 组，解析后 JSON 深度相等 + 渲染文本逐字节相等
// 输出：fixtures/dartout/（渲染文本 + 解析后 JSON）

import 'dart:convert';
import 'dart:io';

import 'package:spike/src/s5_evaluator.dart';

String? deepCmp(Object? a, Object? b, String path) {
  if (a == null && b == null) return null;
  if (a is num && b is num) {
    return a == b ? null : '$path: $a != $b';
  }
  if (a is String && b is String) {
    return a == b ? null : '$path: "$a" != "$b"';
  }
  if (a is bool && b is bool) {
    return a == b ? null : '$path: $a != $b';
  }
  if (a is List && b is List) {
    if (a.length != b.length) {
      return '$path: list length ${a.length} != ${b.length}';
    }
    for (var i = 0; i < a.length; i++) {
      final d = deepCmp(a[i], b[i], '$path[$i]');
      if (d != null) return d;
    }
    return null;
  }
  if (a is Map && b is Map) {
    final ak = a.keys.toSet();
    final bk = b.keys.toSet();
    if (ak.length != bk.length || !ak.containsAll(bk)) {
      final onlyA = ak.difference(bk).toList();
      final onlyB = bk.difference(ak).toList();
      return '$path: keys differ; only-in-ours=$onlyA only-in-gt=$onlyB';
    }
    for (final k in (ak.toList()..sort())) {
      final d = deepCmp(a[k], b[k], '$path.$k');
      if (d != null) return d;
    }
    return null;
  }
  return '$path: type ${a.runtimeType} vs ${b.runtimeType} '
      '($a vs $b)';
}

void main() {
  final spikeDir = Directory.current.path;
  final upstream = _fwd('$spikeDir/upstream');
  final fixtures = _fwd('$spikeDir/fixtures');
  final logosDir = '$upstream/config/logos';

  final contexts =
      jsonDecode(File('$fixtures/contexts.json').readAsStringSync(encoding: utf8))
          as Map<String, dynamic>;

  final tplDir = Directory('$upstream/config/templates');
  final templates = tplDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final outText = Directory('$fixtures/dartout')..createSync(recursive: true);
  File('$fixtures/dartout/README.txt')
    ..createSync(recursive: true)
    ..writeAsStringSync('Dart 求值器渲染产物（对比 groundtruth/）\n');

  var pass = 0;
  var fail = 0;
  for (final tpl in templates) {
    final path = _fwd(tpl.path);
    final stem = path
        .substring(path.lastIndexOf('/') + 1)
        .replaceAll('.json', '');
    final src = File(path).readAsStringSync(encoding: utf8);

    for (final entry in contexts.entries) {
      final fxName = entry.key;
      final ctx = entry.value as Map<String, dynamic>;
      final filePath = ctx['file_path'] as String;
      final fileName = filePath
          .substring(filePath.lastIndexOf('/') + 1)
          .split('.')
          .first;

      final env = Env(
        vars: {
          'exif': ctx['exif'],
          'file_path': filePath,
          'file_dir': ctx['file_dir'],
          'filename': fileName,
        },
        logosDirPath: logosDir,
      );

      String verdict;
      String detail = '';
      String rendered;
      try {
        rendered = renderTemplate(src, env);
      } on TemplateError catch (e) {
        fail++;
        print('FAIL render $stem __ $fxName : $e');
        continue;
      }
      File('${outText.path}/${stem}__${fxName}.txt')
          .writeAsStringSync(rendered, encoding: utf8);

      // ① 渲染文本逐字节对比
      final gtTextFile =
          File('$fixtures/groundtruth_text/${stem}__${fxName}.txt');
      if (gtTextFile.existsSync()) {
        final gtText = gtTextFile.readAsStringSync(encoding: utf8);
        if (gtText != rendered) {
          fail++;
          print('FAIL text $stem __ $fxName（字节不等）');
          continue;
        }
      }

      // ② 解析后 JSON 深度对比
      final gtFile = File('$fixtures/groundtruth/${stem}__${fxName}.json');
      try {
        final ours = jsonDecode(rendered);
        final gt = jsonDecode(gtFile.readAsStringSync(encoding: utf8));
        final diff = deepCmp(ours, gt, r'$');
        if (diff != null) {
          verdict = 'FAIL';
          detail = diff;
          fail++;
        } else {
          verdict = 'PASS';
          pass++;
        }
        File('${outText.path}/${stem}__${fxName}.json').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(ours),
            encoding: utf8);
      } on FormatException catch (e) {
        verdict = 'FAIL';
        detail = 'jsonDecode 失败: ${e.message}';
        fail++;
      }
      print('$verdict $stem __ $fxName${detail.isEmpty ? '' : ' :: $detail'}');
    }
  }

  print('----');
  print('PASS $pass / ${pass + fail}');
  exit(fail == 0 ? 0 : 1);
}

String _fwd(String p) => p.replaceAll(r'\', '/');
