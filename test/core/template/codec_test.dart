// TemplateJsonCodec 单测：结构错误类型化 + 保序 + x 键透传。

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/errors.dart';
import 'package:lensmark/core/template/json_codec.dart';

void main() {
  const codec = TemplateJsonCodec();

  group('decode 结构错误', () {
    test('顶层非数组', () {
      expect(
        () => codec.decode('{"processor_name":"solid_color"}'),
        throwsA(isA<TemplateError>().having(
            (e) => e.message, 'message', contains('顶层必须是数组'))),
      );
    });

    test('空数组', () {
      expect(
        () => codec.decode('[]'),
        throwsA(isA<TemplateError>().having(
            (e) => e.message, 'message', contains('至少 1 个节点'))),
      );
    });

    test('非法 JSON', () {
      expect(
        () => codec.decode('[{"a":1,}]'),
        throwsA(isA<TemplateError>()
            .having((e) => e.message, 'message', contains('合法 JSON'))),
      );
    });

    test('节点非对象', () {
      expect(
        () => codec.decode('[42]'),
        throwsA(isA<TemplateError>()
            .having((e) => e.message, 'message', contains('节点必须是对象'))),
      );
    });
  });

  group('encode 语义', () {
    test('保插入序（round-trip 后字段顺序不变）', () {
      const src = '[{"zzz":1,"processor_name":"solid_color","aaa":2}]';
      final encoded = codec.encode(codec.decode(src));
      final i1 = encoded.indexOf('"zzz"');
      final i2 = encoded.indexOf('"processor_name"');
      final i3 = encoded.indexOf('"aaa"');
      expect(i1, lessThan(i2));
      expect(i2, lessThan(i3));
    });

    test('x 扩展键透传', () {
      const src =
          '[{"processor_name":"solid_color","x":{"app":"lensmark","note":"前向兼容"}}]';
      final encoded = codec.encode(codec.decode(src));
      final decoded =
          (jsonDecode(encoded) as List)[0] as Map<String, Object?>;
      expect((decoded['x'] as Map)['app'], 'lensmark');
    });

    test('CJK 与 unicode 不转义（ensureAscii=false 语义）', () {
      const src = '[{"processor_name":"rich_text","text":"东京 / 尼康"}]';
      final encoded = codec.encode(codec.decode(src));
      expect(encoded, contains('东京'));
    });

    test('数值类型保持（int 不变 double）', () {
      const src =
          '[{"processor_name":"solid_color","width":1920,"height":0.5}]';
      final decoded =
          (jsonDecode(codec.encode(codec.decode(src))) as List)[0]
              as Map<String, Object?>;
      expect(decoded['width'], 1920);
      expect(decoded['height'], 0.5);
    });
  });
}
