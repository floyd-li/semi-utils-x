// Watermark 处理器测试：画布尺寸 / 槽位 / Logo / 分隔线 / 时间戳。
// 端到端（7 模板全渲染）见 template_e2e_test.dart。

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/processors.dart';
import 'package:lensmark/core/pipeline/processors/watermark.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

Future<(int, int, int, int)> pixel(ui.Image img, int x, int y) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final i = (y * img.width + x) * 4;
  final b = data!.buffer.asUint8List();
  return (b[i], b[i + 1], b[i + 2], b[i + 3]);
}

void main() {
  final fonts = FontRepository();

  setUpAll(() async {
    await fonts.load(
        'Roboto', File('spike/upstream/config/fonts/Roboto-Regular.ttf').readAsBytesSync());
  });

  test('watermark：默认条高 12%（截断语义）+ 白底', () async {
    // 100x80 → bottom_margin = int(9.6) = 9；画布 100x89
    final img = await renderToImage(100, 80, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 100, 80),
          ui.Paint()..color = const ui.Color(0xFF334455));
    });
    final out = await const WatermarkProcessor().process(
      RenderContext(exif: const {}, imageResolver: (_) async => null, fonts: fonts),
      const ProcessorNode({'processor_name': 'watermark'}),
      [img],
    );
    expect(out.single.width, 100);
    expect(out.single.height, 80 + 9);
    // 底条白底（默认 color=white）
    expect(await pixel(out.single, 50, 85), (255, 255, 255, 255));
    // 主图区颜色保持
    expect(await pixel(out.single, 50, 40), (51, 68, 85, 255));
  });

  test('watermark：四槽文本渲染（子流水线递归）', () async {
    final img = await renderToImage(500, 300, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 500, 300),
          ui.Paint()..color = const ui.Color(0xFF222222));
    });
    final out = await const WatermarkProcessor().process(
      RenderContext(
        exif: const {},
        imageResolver: (_) async => null,
        fonts: fonts,
        processorLookup: _registry().byName,
      ),
      const ProcessorNode({
        'processor_name': 'watermark',
        'left_top': {
          'processor_name': 'rich_text',
          'text': 'LT',
          'font_path': 'Roboto',
          'color': 'red',
        },
        'left_bottom': {
          'processor_name': 'rich_text',
          'text': 'LB',
          'font_path': 'Roboto',
        },
      }),
      [img],
    );
    // bottom_margin = 36；槽高 = int(36*0.3) = 10 → 文本条占左下区域
    expect(out.single.height, 336);
    // 左侧有非白色像素（文本区）——粗扫底部左区
    final data =
        await out.single.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var nonWhite = 0;
    for (var y = 300; y < 336; y++) {
      for (var x = 12; x < 100; x++) {
        final i = (y * out.single.width + x) * 4;
        if (bytes[i] < 250 || bytes[i + 1] < 250 || bytes[i + 2] < 250) {
          nonWhite++;
        }
      }
    }
    expect(nonWhite, greaterThan(10));
  });

  test('watermark：右 Logo + 分隔线', () async {
    // 合成 10x10 蓝 logo
    final logo = await renderToImage(10, 10, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 10, 10),
          ui.Paint()..color = const ui.Color(0xFF0000FF));
    });
    final logoData = await logo.toByteData(format: ui.ImageByteFormat.png);
    final logoBytes = logoData!
        .buffer.asUint8List(logoData.offsetInBytes, logoData.lengthInBytes);
    Future<Uint8List?> resolver(String path) async =>
        path == 'test://logo' ? logoBytes : null;

    final img = await renderToImage(300, 200, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 300, 200),
          ui.Paint()..color = const ui.Color(0xFF999999));
    });
    final out = await const WatermarkProcessor().process(
      RenderContext(
          exif: const {},
          imageResolver: resolver,
          fonts: fonts,
          processorLookup: _registry().byName),
      const ProcessorNode({
        'processor_name': 'watermark',
        'right_logo': 'test://logo',
        'delimiter_color': 'red',
        'delimiter_width': 3,
        'left_top': {
          'processor_name': 'rich_text',
          'text': 'RT',
          'font_path': 'Roboto',
        },
        'right_top': {
          'processor_name': 'rich_text',
          'text': 'RT',
          'font_path': 'Roboto',
        },
      }),
      [img],
    );
    // 底部右侧应存在蓝色（logo）与红色（分隔线）像素
    final data =
        await out.single.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var blue = 0;
    var red = 0;
    for (var y = 200; y < out.single.height; y++) {
      for (var x = 200; x < 300; x++) {
        final i = (y * out.single.width + x) * 4;
        if (bytes[i + 2] > 200 && bytes[i] < 100) blue++;
        if (bytes[i] > 200 && bytes[i + 1] < 100) red++;
      }
    }
    expect(blue, greaterThan(20));
    expect(red, greaterThan(5));
  });

  test('watermark_with_timestamp：右下角文本', () async {
    final img = await renderToImage(400, 300, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 400, 300),
          ui.Paint()..color = const ui.Color(0xFF0A0A0A));
    });
    final out = await const WatermarkWithTimestampProcessor().process(
      RenderContext(
          exif: const {},
          imageResolver: (_) async => null,
          fonts: fonts,
          processorLookup: _registry().byName),
      const ProcessorNode({
        'processor_name': 'watermark_with_timestamp',
        'text_segments': [
          {'text': '2024', 'font_path': 'Roboto', 'color': 'white'},
        ],
      }),
      [img],
    );
    // 画布尺寸不变（贴图不扩边）
    expect(out.single.width, 400);
    expect(out.single.height, 300);
    // 右下区域有白色文本
    final data =
        await out.single.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var white = 0;
    for (var y = 285; y < 300; y++) {
      for (var x = 330; x < 400; x++) {
        final i = (y * out.single.width + x) * 4;
        if (bytes[i] > 200 && bytes[i + 1] > 200) white++;
      }
    }
    expect(white, greaterThan(5));
  });

  test('17 处理器注册完整（与原版一致）', () {
    final registry = _registry();
    const expected = {
      'alignment', 'blur', 'concat', 'crop', 'gradient_color', 'image',
      'margin', 'margin_with_ratio', 'multi_rich_text', 'resize',
      'rich_text', 'rounded_corner', 'shadow', 'solid_color', 'trim',
      'watermark', 'watermark_with_timestamp',
    };
    final names = {for (final p in registry.processors) p.name};
    expect(names, expected);
  });
}


ProcessorRegistry _registry() => ProcessorRegistry(allProcessors);
