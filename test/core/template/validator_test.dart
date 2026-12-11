// Validator 表格驱动测试（W1：fixtures/security 的 16 个攻击向量全拒 + 合法模板无误杀）。
// 数据来源：M0 S7 生成向量 + W1 实测修正（weights/offset 负数合法、{{ 值跳过）。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/template/validator.dart';

void main() {
  const validator = TemplateValidator();

  final files = Directory('fixtures/security')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList();

  test('向量夹具齐全（≥ 14）', () {
    expect(files.length, greaterThanOrEqualTo(14));
  });

  for (final f in files) {
    final name = f.uri.pathSegments.last;
    final bytes = f.readAsBytesSync();
    final isGood = name.startsWith('good');

    test(name, () {
      final violations = validator.validateBytes(bytes);
      if (isGood) {
        expect(violations, isEmpty, reason: '$name 不应误杀');
      } else {
        expect(violations, isNotEmpty, reason: '$name 必须被拒绝');
        // ignore: avoid_print
        print('  $name -> ${violations.map((v) => v.rule).join(',')}');
      }
    });
  }

  group('结构化边界（内存构造）', () {
    test('文件 > 1MB', () {
      final big = utf8.encode(
          '[{"processor_name":"solid_color","color":"${'a' * (1024 * 1024)}"}]');
      expect(
        validator.validateBytes(big).any((v) => v.rule == 'file/size'),
        isTrue,
      );
    });

    test('非 UTF-8 字节', () {
      const badUtf8 = [0x5B, 0x7B, 0xFF, 0xFE, 0x7D, 0x5D];
      expect(
        validator.validateBytes(badUtf8).any((v) => v.rule == 'file/encoding'),
        isTrue,
      );
    });

    test('select 负索引仍拒绝', () {
      const text = '[{"processor_name":"alignment","select":"[-1]"}]';
      expect(
        validator.validateText(text).any((v) => v.rule == 'param/select'),
        isTrue,
      );
    });

    test('含 {{ 的二次解析字段跳过（原版语义）', () {
      const text =
          '[{"processor_name":"alignment","offsets":"{{[[0,0],[vh(5), vh(5)]]}}"}]';
      expect(validator.validateText(text), isEmpty);
    });

    test('weights/offset 负数合法（原版实测用）', () {
      const text =
          '[{"processor_name":"concat","weights":"[100,-100]","offset":"[0, -12]"}]';
      expect(validator.validateText(text), isEmpty);
    });

    test('51 节点', () {
      final text =
          '[${List.filled(51, '{"processor_name":"solid_color","width":1,"height":1}').join(',')}]';
      expect(
        validator.validateText(text).any((v) => v.rule == 'nodes/count'),
        isTrue,
      );
    });

    test('未知 processor', () {
      const text = '[{"processor_name":"eval"}]';
      expect(
        validator.validateText(text).any((v) => v.rule == 'node/processor'),
        isTrue,
      );
    });

    test('路径四连：绝对/盘符/../嵌套穿越', () {
      for (final path in [
        '/etc/passwd',
        r'C:\Windows\evil.ttf',
        '../../secret.ttf',
        'fonts/../../x.ttf',
      ]) {
        final text =
            '[{"processor_name":"rich_text","text":"a","font_path":${jsonEncode(path)}}]';
        expect(
          validator
              .validateText(text)
              .any((v) => v.rule.startsWith('path/')),
          isTrue,
          reason: '路径 $path 应被拒绝',
        );
      }
    });
  });
}
