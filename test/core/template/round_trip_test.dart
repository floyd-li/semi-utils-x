// W1 出口②：7 模板 round-trip 语义等价 + 与原版 Jinja2 渲染逐字节一致。
// 数据：fixtures/templates/（原版 7 模板）× fixtures/expected_render/（21 组
// 原版渲染真值，M0 S5 生成）。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/template/expressions.dart';
import 'package:lensmark/core/template/json_codec.dart';
import 'package:lensmark/core/template/validator.dart';
import 'package:yaml/yaml.dart';

void main() {
  const codec = TemplateJsonCodec();
  const validator = TemplateValidator();

  // groundtruth 的 auto_logo 产物是 upstream Logo 绝对路径（S5 环境事实）
  final logos = [
    const LogoAsset('apple',
        'D:/personal/semi-utils-x/spike/upstream/config/logos/apple.png'),
    const LogoAsset('canon',
        'D:/personal/semi-utils-x/spike/upstream/config/logos/canon.png'),
    const LogoAsset('default',
        'D:/personal/semi-utils-x/spike/upstream/config/logos/default.png'),
    const LogoAsset('nikon',
        'D:/personal/semi-utils-x/spike/upstream/config/logos/nikon.png'),
    const LogoAsset('sony',
        'D:/personal/semi-utils-x/spike/upstream/config/logos/sony.png'),
  ];

  // 同步读取（test/group 注册发生在收集阶段）
  final yamlText =
      File('fixtures/expressions.yaml').readAsStringSync(encoding: utf8);
  final contextsYaml = (loadYaml(yamlText) as YamlMap)['contexts'] as YamlMap;
  final contexts = <String, Map<String, Object?>>{
    for (final entry in contextsYaml.entries)
      entry.key as String: _convert(entry.value) as Map<String, Object?>,
  };
  final templateFiles = Directory('fixtures/templates')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList();

  test('模板夹具齐全（7 个）', () {
    expect(templateFiles.length, 7);
  });

  for (final f in templateFiles) {
    final stem = f.path.split(Platform.pathSeparator).last;
    final stemNoExt = stem.replaceAll('.json', '');
    final src = f.readAsStringSync(encoding: utf8);

    group(stemNoExt, () {
      test('Validator 无误杀', () {
        expect(validator.validateText(src), isEmpty);
      });

      test('Codec round-trip 语义等价', () {
        final template = codec.decode(src);
        final encoded = codec.encode(template);
        final decodedAgain = codec.decode(encoded);
        expect(
          const JsonEncoder().convert(
              [for (final n in decodedAgain.nodes) n.fields]),
          const JsonEncoder()
              .convert([for (final n in template.nodes) n.fields]),
        );
      });

      test('模板可渲染为合法 JSON（F6）', () {
        for (final ctx in contexts.entries) {
          final env = ExpressionEnv(vars: ctx.value, logos: logos);
          final rendered = renderTemplate(src, env);
          expect(
            () => codec.decode(rendered),
            returnsNormally,
            reason: '${ctx.key} 渲染产物应为合法 JSON',
          );
        }
      });

      for (final ctx in contexts.entries) {
        test('渲染 = 原版真值 ${ctx.key}', () {
          final expected = File(
            'fixtures/expected_render/${stemNoExt}__${ctx.key}.txt',
          ).readAsStringSync(encoding: utf8);
          final env = ExpressionEnv(vars: ctx.value, logos: logos);
          expect(renderTemplate(src, env), expected);
        });
      }
    });
  }
}

/// YamlMap → `Map<String, Object?>`（递归解包）。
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
