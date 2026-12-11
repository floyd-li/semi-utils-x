// 合并器测试：alignment（对齐/偏移取负/weights 重排）+ concat（方向/spacing/对齐）。

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/pipeline/processors/mergers.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

RenderContext ctx({double scale = 1.0}) => RenderContext(
      exif: const {},
      imageResolver: (_) async => null,
      fonts: FontRepository(),
      scale: scale,
    );

Future<ui.Image> red(int w, int h) => renderToImage(w, h, (canvas) {
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          ui.Paint()..color = const ui.Color(0xFFFF0000));
    });

Future<(int, int, int, int)> pixel(ui.Image img, int x, int y) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final i = (y * img.width + x) * 4;
  final b = data!.buffer.asUint8List();
  return (b[i], b[i + 1], b[i + 2], b[i + 3]);
}

void main() {
  test('alignment：center 居中叠放（画布 = 最大宽高）', () async {
    final a = await red(60, 40);
    final b = await red(30, 20);
    final out = await const AlignmentProcessor().process(
      ctx(),
      const ProcessorNode({'processor_name': 'alignment'}),
      [a, b],
    );
    expect(out.single.width, 60);
    expect(out.single.height, 40);
    // 小图居中：红点
    expect(await pixel(out.single, 45, 30), (255, 0, 0, 255));
  });

  test('alignment：offsets 取负（原版语义）', () async {
    final a = await red(60, 40);
    // b 居中于 (20,10)；offsets [10, 5] → 取负 → (10, 5)；蓝色与红底区分
    final blue = await renderToImage(20, 20, (canvas) {
      canvas.drawRect(
          const ui.Rect.fromLTWH(0, 0, 20, 20),
          ui.Paint()..color = const ui.Color(0xFF0000FF));
    });
    final out2 = await const AlignmentProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'alignment',
        'offsets': '[[10, 5]]',
      }),
      [a, blue],
    );
    // 蓝块中心 (10+10, 5+10) = (20, 15)
    expect(await pixel(out2.single, 20, 15), (0, 0, 255, 255));
    expect(await pixel(out2.single, 45, 30), (255, 0, 0, 255)); // 红底
  });

  test('alignment：weights 升序重排（后画的在上）', () async {
    final redImg = await red(40, 40);
    final blueImg = await renderToImage(40, 40, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 40, 40),
          ui.Paint()..color = const ui.Color(0xFF0000FF));
    });
    // weights [1, 0]：升序 → blue(0) 先画（下层）、red(1) 后画（上层）
    final out = await const AlignmentProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'alignment',
        'weights': '[1, 0]',
      }),
      [redImg, blueImg],
    );
    expect(await pixel(out.single, 20, 20), (255, 0, 0, 255));
  });

  test('concat：horizontal + spacing', () async {
    final a = await red(30, 10);
    final b = await red(20, 10);
    final out = await const ConcatProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'concat',
        'spacing': 5,
      }),
      [a, b],
    );
    expect(out.single.width, 30 + 5 + 20);
    expect(out.single.height, 10);
  });

  test('concat：vertical + 透明背景（spacing 区 alpha=0）', () async {
    final a = await red(10, 30);
    final b = await red(10, 20);
    final out = await const ConcatProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'concat',
        'direction': 'vertical',
        'spacing': 5,
      }),
      [a, b],
    );
    expect(out.single.width, 10);
    expect(out.single.height, 30 + 5 + 20);
    expect((await pixel(out.single, 5, 32)).$4, 0); // spacing 区透明
  });

  test('concat：alignment=bottom 对齐（默认）', () async {
    final a = await red(30, 20);
    final b = await red(20, 10);
    final out = await const ConcatProcessor().process(
      ctx(),
      const ProcessorNode({
        'processor_name': 'concat',
        'spacing': 0,
      }),
      [a, b],
    );
    // b 底对齐：底部行 (25,19) 是 b 的红
    expect(await pixel(out.single, 25, 19), (255, 0, 0, 255));
  });

  test('concat：spacing 乘 scale（预览）', () async {
    final a = await red(30, 10);
    final b = await red(20, 10);
    final out = await const ConcatProcessor().process(
      ctx(scale: 0.5),
      const ProcessorNode({
        'processor_name': 'concat',
        'spacing': 10,
      }),
      [a, b],
    );
    expect(out.single.width, 30 + 5 + 20); // spacing 10×0.5=5
  });
}
