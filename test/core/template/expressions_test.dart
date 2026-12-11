// 表达式求值器表格驱动测试（W1 出口①：fixtures/expressions.yaml 全部用例）。
// 数据来源为 M0 S5/S7 验证成果——本测试同时是回归基线。
// 注意：用例读取必须同步（test 注册发生在收集阶段）。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/template/expressions.dart';
import 'package:yaml/yaml.dart';

void main() {
  // Logo 清单（模拟内置资源；S7 定稿：Env 注入、求值器零 I/O）
  const logos = [
    LogoAsset('apple', 'assets/logos/apple.png'),
    LogoAsset('canon', 'assets/logos/canon.png'),
    LogoAsset('default', 'assets/logos/default.png'),
    LogoAsset('nikon', 'assets/logos/nikon.png'),
    LogoAsset('sony', 'assets/logos/sony.png'),
  ];

  final text =
      File('fixtures/expressions.yaml').readAsStringSync(encoding: utf8);
  final doc = loadYaml(text) as YamlMap;

  final env = <String, ExpressionEnv>{
    for (final entry in (doc['contexts'] as YamlMap).entries)
      entry.key as String: ExpressionEnv(
        vars: _convert(entry.value) as Map<String, Object?>,
        logos: logos,
      ),
  };

  final cases = <Map<String, Object?>>[
    for (final c in (doc['cases'] as YamlList))
      {
        'name': (c as YamlMap)['name'] as String,
        'expr': c['expr'] as String,
        'context': c['context'] as String,
        if (c['expect'] != null) 'expect': c['expect'] as String,
        if (c['expect_error'] != null)
          'expect_error': c['expect_error'] as String,
      },
  ];

  final plainEnv = env['nikon_full']!;

  test('用例数量覆盖（≥ 40）', () {
    expect(cases.length, greaterThanOrEqualTo(40));
  });

  for (final c in cases) {
    final name = c['name'] as String;
    test(name, () {
      final e = env[c['context'] as String]!;
      final expr = c['expr'] as String;
      if (c['expect_error'] != null) {
        expect(
          () => evaluate(expr, e),
          throwsA(
            isA<TemplateError>().having(
              (err) => err.toString(),
              'message',
              contains(c['expect_error'] as String),
            ),
          ),
          reason: '$name: $expr',
        );
      } else {
        final value = evaluate(expr, e);
        expect(
          jinjaStr(value),
          c['expect'],
          reason: '$name: $expr -> "${jinjaStr(value)}"',
        );
      }
    });
  }

  group('renderTemplate 语义（F6/单遍）', () {
    test('值中 {{ }} 不再求值（防注入）', () {
      const injectionEnv = ExpressionEnv(
        vars: {'exif': {'Make': '{{file_path}}'}},
      );
      expect(
        renderTemplate('{{exif.Make}}', injectionEnv),
        '{{file_path}}',
      );
    });

    test('Jinja 语句/注释块被拒绝', () {
      expect(
        () =>
            renderTemplate('{% for x in y %}{{x}}{% endfor %}', plainEnv),
        throwsA(isA<TemplateError>()),
      );
    });

    test('keep_trailing_newline=false：去掉末尾单个换行', () {
      expect(renderTemplate('a\n', plainEnv), 'a');
    });

    test('表达式长度 ≤ 1024 强制', () {
      expect(
        () => renderTemplate('{{${'x' * 1100}}}}', plainEnv),
        throwsA(isA<TemplateError>()),
      );
    });

    test('空表达式语法错误', () {
      expect(
        () => renderTemplate('{{}}', plainEnv),
        throwsA(isA<TemplateError>()),
      );
    });
  });
}

/// YamlMap 转 （递归解包为普通 Dart 值）。
Object? _convert(Object? v) {
  if (v is YamlMap) {
    return <String, Object?>{
      for (final e in v.entries) e.key as String: _convert(e.value),
    };
  }
  if (v is YamlList) {
    return [for (final item in v) _convert(item)];
  }
  return v;
}
