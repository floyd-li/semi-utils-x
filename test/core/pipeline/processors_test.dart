// 处理器行为测试（B1 批：11 个非文本处理器；尺寸/颜色/alpha 断言）。
// Golden 基线（视觉）见 golden_test.dart。

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/processors/generators.dart';
import 'package:lensmark/core/pipeline/processors/geometry.dart';
import 'package:lensmark/core/pipeline/processors/shape.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

final fonts = FontRepository();
const emptyResolver = ImageNullResolver();

class ImageNullResolver {
  const ImageNullResolver();

  Future<Uint8List?> call(String path) async => null;
}

Future<List<ui.Image>> run1(
  Processor p,
  Map<String, Object?> fields,
  List<ui.Image> buffer, {
  double scale = 1.0,
  Map<String, String> exif = const {},
}) async {
  final ctx = RenderContext(
    exif: exif,
    imageResolver: emptyResolver.call,
    fonts: fonts,
    scale: scale,
  );
  return p.process(ctx, ProcessorNode(fields), buffer);
}

Future<ui.Image> solid(int w, int h, ui.Color color) =>
    renderToImage(w, h, (canvas) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = color,
      );
    });

Future<(int, int, int, int)> pixel(ui.Image img, int x, int y) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final i = (y * img.width + x) * 4;
  final b = data!.buffer.asUint8List();
  return (b[i], b[i + 1], b[i + 2], b[i + 3]);
}

void main() {
  test('solid_color：尺寸与颜色', () async {
    final out = await run1(const SolidColorProcessor(),
        {'width': 40, 'height': 30, 'color': 'red'}, []);
    expect(out, hasLength(1));
    expect(out.single.width, 40);
    expect(out.single.height, 30);
    expect(await pixel(out.single, 20, 15), (255, 0, 0, 255));
  });

  test('solid_color：颜色元组与 #RRGGBB', () async {
    final out = await run1(const SolidColorProcessor(),
        {'width': 4, 'height': 4, 'color': '(232,141,52)'}, []);
    expect(await pixel(out.single, 2, 2), (232, 141, 52, 255));
  });

  test('gradient_color：horizontal 两端颜色 + easing 中点', () async {
    final out = await run1(
      const GradientColorProcessor(),
      {
        'width': 100,
        'height': 10,
        'start_color': '#000000',
        'end_color': '#FFFFFF',
        'direction': 'horizontal',
      },
      [],
    );
    final start = await pixel(out.single, 0, 5);
    final end = await pixel(out.single, 99, 5);
    expect(start.$1, lessThan(3));
    expect(255 - end.$1, lessThan(3));
    final mid = await pixel(out.single, 50, 5);
    expect(mid.$1, inInclusiveRange(120, 135)); // linear 中点 ≈ 128
  });

  test('gradient_color：ease_in 中点应偏暗', () async {
    final out = await run1(
      const GradientColorProcessor(),
      {
        'width': 100,
        'height': 10,
        'start_color': '#000000',
        'end_color': '#FFFFFF',
        'direction': 'horizontal',
        'interpolate_method': 'ease_in',
      },
      [],
    );
    final mid = await pixel(out.single, 50, 5);
    expect(mid.$1, lessThan(90)); // t²=0.25 → ≈64
  });

  test('resize：绝对宽高 + 单边保持比例', () async {
    final src = await solid(200, 100, const ui.Color(0xFF00FF00));
    final both = await run1(
        const ResizeProcessor(), {'width': 50, 'height': 40}, [src]);
    expect(both.single.width, 50);
    expect(both.single.height, 40);

    final onlyW = await run1(const ResizeProcessor(), {'width': 50}, [src]);
    expect(onlyW.single.width, 50);
    expect(onlyW.single.height, 25); // 100 × 50/200
  });

  test('resize：scale 比率', () async {
    final src = await solid(200, 100, const ui.Color(0xFF00FF00));
    final out = await run1(const ResizeProcessor(), {'scale': 0.5}, [src]);
    expect(out.single.width, 100);
    expect(out.single.height, 50);
  });

  test('resize：预览缩放（绝对参数乘 scale）', () async {
    final src = await solid(200, 100, const ui.Color(0xFF00FF00));
    final out = await run1(
      const ResizeProcessor(),
      {'width': 100, 'height': 80},
      [src],
      scale: 0.5,
    );
    expect(out.single.width, 50);
    expect(out.single.height, 40);
  });

  test('crop：默认居中', () async {
    // 200x100 红底 + 左上角 20x20 蓝块
    final src = await renderToImage(200, 100, (canvas) {
      canvas
        ..drawRect(
            const ui.Rect.fromLTWH(0, 0, 200, 100),
            ui.Paint()..color = const ui.Color(0xFFFF0000))
        ..drawRect(
            const ui.Rect.fromLTWH(0, 0, 20, 20),
            ui.Paint()..color = const ui.Color(0xFF0000FF));
    });
    final out = await run1(
        const CropProcessor(), {'width': 20, 'height': 20}, [src]);
    expect(out.single.width, 20);
    // 居中裁剪 → 左上蓝块不在裁剪区，全红
    expect(await pixel(out.single, 10, 10), (255, 0, 0, 255));
  });

  test('crop：offset 相对居中（负偏移捕获左上蓝块）', () async {
    final src = await renderToImage(200, 100, (canvas) {
      canvas
        ..drawRect(
            const ui.Rect.fromLTWH(0, 0, 200, 100),
            ui.Paint()..color = const ui.Color(0xFFFF0000))
        ..drawRect(
            const ui.Rect.fromLTWH(0, 0, 20, 20),
            ui.Paint()..color = const ui.Color(0xFF0000FF));
    });
    // 居中位 = (90,40)；移到 (0,0) 需偏移 (-90,-40)（原版 filters.py 语义）
    final out = await run1(const CropProcessor(),
        {'width': 20, 'height': 20, 'offset': '[-90, -40]'}, [src]);
    expect(await pixel(out.single, 10, 10), (0, 0, 255, 255));
  });

  test('margin：四边留白与颜色', () async {
    final src = await solid(100, 50, const ui.Color(0xFF0000FF));
    final out = await run1(
      const MarginProcessor(),
      {
        'left_margin': 10,
        'right_margin': 20,
        'top_margin': 5,
        'bottom_margin': 15,
        'margin_color': 'white',
      },
      [src],
    );
    expect(out.single.width, 130);
    expect(out.single.height, 70);
    expect(await pixel(out.single, 0, 0), (255, 255, 255, 255));
    expect(await pixel(out.single, 15, 10), (0, 0, 255, 255)); // 原图区
  });

  test('margin_with_ratio：3:2 补齐', () async {
    final src = await solid(300, 200, const ui.Color(0xFF00FF00)); // 已是 3:2
    final out = await run1(
        const MarginWithRatioProcessor(), {'ratio': '3:2'}, [src]);
    expect(out.single.width, 300);
    expect(out.single.height, 200);

    final tall = await solid(200, 300, const ui.Color(0xFF00FF00));
    final padded = await run1(
      const MarginWithRatioProcessor(), {'ratio': '3:2'}, [tall]);
    expect(padded.single.width, 450); // 200/300 < 1.5 → 宽补到 300×1.5
    expect(padded.single.height, 300);
  });

  test('margin_with_ratio：缺省取 EXIF 宽高比', () async {
    final src = await solid(100, 100, const ui.Color(0xFF00FF00));
    final out = await run1(const MarginWithRatioProcessor(), {}, [src],
        exif: const {'ImageWidth': '4000', 'ImageHeight': '3000'});
    expect(out.single.width, 133); // 100 → 100×(4/3)
    expect(out.single.height, 100);
  });

  test('rounded_corner：中心不透明、角落透明', () async {
    final src = await solid(100, 100, const ui.Color(0xFF0000FF));
    final out = await run1(
        const RoundedCornerProcessor(), {'border_radius': 20}, [src]);
    expect(out.single.width, 100);
    expect(await pixel(out.single, 50, 50), (0, 0, 255, 255));
    expect((await pixel(out.single, 1, 1)).$4, 0); // 角落 alpha=0
  });

  test('shadow：画布扩展 2×radius', () async {
    final src = await solid(100, 100, const ui.Color(0xFF0000FF));
    final out = await run1(
        const ShadowProcessor(), {'shadow_radius': 30}, [src]);
    expect(out.single.width, 100 + 2 * 60);
    expect(out.single.height, 100 + 2 * 60);
    // 原图保持
    expect(await pixel(out.single, 60 + 50, 60 + 50), (0, 0, 255, 255));
  });

  test('blur：中心色保持（纯色图模糊不变）', () async {
    final src = await solid(100, 100, const ui.Color(0xFF336699));
    final out = await run1(const BlurProcessor(), {'blur_radius': 10}, [src]);
    expect(out.single.width, 100);
    final c = await pixel(out.single, 50, 50);
    expect((c.$1 - 51).abs(), lessThan(10));
    expect((c.$3 - 153).abs(), lessThan(20));
  });

  test('trim：裁除纯色背景', () async {
    // 白底 100x80，中间 (20,15)-(80,55) 红块
    final src = await renderToImage(100, 80, (canvas) {
      canvas
        ..drawRect(const ui.Rect.fromLTWH(0, 0, 100, 80),
            ui.Paint()..color = const ui.Color(0xFFFFFFFF))
        ..drawRect(const ui.Rect.fromLTWH(20, 15, 60, 40),
            ui.Paint()..color = const ui.Color(0xFFFF0000));
    });
    final out = await run1(const TrimProcessor(), {}, [src]);
    expect(out.single.width, 60);
    expect(out.single.height, 40);
    final corner = await pixel(out.single, 0, 0);
    final center = await pixel(out.single, 30, 20);
    expect(corner.$1, 255);
    expect(corner.$2, lessThan(120)); // 边缘抗锯齿混白
    expect(center, (255, 0, 0, 255));
  });

  test('trim：单边裁剪（trim_left=false）', () async {
    final src = await renderToImage(100, 40, (canvas) {
      canvas
        ..drawRect(const ui.Rect.fromLTWH(0, 0, 100, 40),
            ui.Paint()..color = const ui.Color(0xFFFFFFFF))
        ..drawRect(const ui.Rect.fromLTWH(20, 10, 60, 20),
            ui.Paint()..color = const ui.Color(0xFF00FF00));
    });
    final out = await run1(
        const TrimProcessor(), {'trim_left': false}, [src]);
    expect(out.single.width, 80); // 100 - 20（右侧）
    expect(out.single.height, 20);
  });

  test('image：resolver 注入（bytes → 图）', () async {
    final logo = await solid(24, 24, const ui.Color(0xFF123456));
    final pngByteData =
        await logo.toByteData(format: ui.ImageByteFormat.png);
    final pngBytes =
        pngByteData!.buffer.asUint8List(pngByteData.offsetInBytes, pngByteData.lengthInBytes);
    final ctx = RenderContext(
      exif: const {},
      imageResolver: (path) async => pngBytes,
      fonts: fonts,
    );
    final out = await const ImageProcessor().process(
      ctx,
      const ProcessorNode({'path': 'assets/logos/test.png'}),
      [],
    );
    expect(out, hasLength(1));
    expect(out.single.width, 24);
  });

  test('image：预览缩放（scale 0.5）', () async {
    final logo = await solid(40, 40, const ui.Color(0xFF123456));
    final pngByteData =
        await logo.toByteData(format: ui.ImageByteFormat.png);
    final pngBytes =
        pngByteData!.buffer.asUint8List(pngByteData.offsetInBytes, pngByteData.lengthInBytes);
    final ctx = RenderContext(
      exif: const {},
      imageResolver: (path) async => pngBytes,
      fonts: fonts,
      scale: 0.5,
    );
    final out = await const ImageProcessor().process(
      ctx,
      const ProcessorNode({'path': 'x.png'}),
      [],
    );
    expect(out.single.width, 20);
    expect(out.single.height, 20);
  });
}
