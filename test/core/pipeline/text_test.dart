// 文本处理器测试：高度缩放语义 / 粗体 ×1.13 / trim / 多段 concat。
// 字体用 upstream 的 Roboto（Apache-2.0）loadFontFromList 注册。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/processors/text.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

void main() {
  final fonts = FontRepository();

  setUpAll(() async {
    for (final (family, file) in [
      ('Roboto', 'spike/upstream/config/fonts/Roboto-Regular.ttf'),
      ('Roboto Bold', 'spike/upstream/config/fonts/Roboto-Bold.ttf'),
    ]) {
      final bytes = File(file).readAsBytesSync();
      await fonts.load(family, bytes);
    }
  });

  RenderContext ctx() => RenderContext(
        exif: const {},
        imageResolver: (_) async => null,
        fonts: fonts,
      );

  test('rich_text：空文本 → 空格占位（仍有高度）', () async {
    final out = await const RichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': '',
        'font_path': 'Roboto',
        'height': 40,
      }),
      [],
    );
    expect(out.single.height, 40);
    expect(out.single.width, greaterThan(0));
  });

  test('rich_text：高度缩放到参数（trim=false 不裁切）', () async {
    final out = await const RichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': 'Hello LensMark',
        'font_path': 'Roboto',
        'height': 48,
      }),
      [],
    );
    expect(out.single.height, 48);
    expect(out.single.width, greaterThan(48)); // 字宽随比例
  });

  test('rich_text：粗体 ×1.13', () async {
    final normal = await const RichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': 'ISO100',
        'font_path': 'Roboto',
        'height': 50,
      }),
      [],
    );
    final bold = await const RichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': 'ISO100',
        'font_path': 'Roboto Bold',
        'is_bold': true,
        'height': 50,
      }),
      [],
    );
    expect(normal.single.height, 50);
    expect(bold.single.height, (50 * 1.13).round());
  });

  test('rich_text：trim=true 高度收紧（字母实际 bbox）', () async {
    final plain = await const RichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': 'ABC',
        'font_path': 'Roboto',
        'height': 60,
        'trim': true,
      }),
      [],
    );
    // trim 后高度 ≤ 60（去掉行高上下空白再缩放）
    expect(plain.single.height, lessThanOrEqualTo(60));
  });

  test('rich_text：预览 scale 乘 height', () async {
    final out = await const RichTextProcessor().process(
      RenderContext(
        exif: const {},
        imageResolver: (_) async => null,
        fonts: fonts,
        scale: 0.5,
      ),
      const ProcessorNode({
        'processor_name': 'rich_text',
        'text': 'Hello',
        'font_path': 'Roboto',
        'height': 60,
      }),
      [],
    );
    expect(out.single.height, 30);
  });

  test('multi_rich_text：两段横向拼接 + spacing', () async {
    final out = await const MultiRichTextProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'multi_rich_text',
        'text_segments': [
          {'text': 'NIKON ', 'font_path': 'Roboto', 'color': 'black'},
          {'text': 'Z 62', 'font_path': 'Roboto Bold', 'is_bold': true, 'color': 'red'},
        ],
        'height': 40,
        'text_spacing': 0,
      }),
      [],
    );
    expect(out.single.height, (40 * 1.13).round()); // 最高段 = 粗体段
    expect(out.single.width, greaterThan(100));
  });
}
