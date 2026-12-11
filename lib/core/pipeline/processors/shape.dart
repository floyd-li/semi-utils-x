// 形状处理器：rounded_corner / shadow / blur / trim（03 §4.2）。
// 模糊 σ 映射：Pillow 的 GaussianBlur radius 即 σ（MaskFilter.blur 直用，
// 差异留给 W3 Golden 校准——02 §4.2）。

import 'dart:ui' as ui;

import '../../template/model.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../processor.dart';
import '../render_context.dart';

class RoundedCornerProcessor extends Processor {
  const RoundedCornerProcessor();

  @override
  String get name => 'rounded_corner';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final radius = ctx.len(getInt(node.fields, 'border_radius', 10)!);
    final out = <ui.Image>[];
    for (final img in buffer) {
      out.add(await renderToImage(img.width, img.height, (canvas) {
        canvas
          ..clipRRect(
            ui.RRect.fromRectAndRadius(
              ui.Rect.fromLTWH(
                  0, 0, img.width.toDouble(), img.height.toDouble()),
              ui.Radius.circular(radius),
            ),
          )
          ..drawImage(img, ui.Offset.zero, ui.Paint());
      }));
    }
    return out;
  }
}

class ShadowProcessor extends Processor {
  const ShadowProcessor();

  @override
  String get name => 'shadow';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final radius = ctx.len(getInt(node.fields, 'shadow_radius', 30)!);
    final color = getColor(node.fields, 'shadow_color') ??
        const ui.Color(0xFF000000);
    final pad = (2 * radius).round(); // 四周扩展 2×radius（03 §4.2）
    final out = <ui.Image>[];
    for (final img in buffer) {
      final w = img.width + 2 * pad;
      final h = img.height + 2 * pad;
      out.add(await renderToImage(w, h, (canvas) {
        final rect = ui.Rect.fromLTWH(pad.toDouble(), pad.toDouble(),
            img.width.toDouble(), img.height.toDouble());
        // 模糊 RRect 阴影 + 原图
        canvas
          ..saveLayer(
            ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
            ui.Paint(),
          )
          ..drawRRect(
            ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(radius)),
            ui.Paint()
              ..color = color
              ..maskFilter =
                  ui.MaskFilter.blur(ui.BlurStyle.normal, radius / 3),
          )
          ..restore()
          ..drawImage(
              img, ui.Offset(pad.toDouble(), pad.toDouble()), ui.Paint());
      }));
    }
    return out;
  }
}

class BlurProcessor extends Processor {
  const BlurProcessor();

  @override
  String get name => 'blur';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final radius = ctx.len(getInt(node.fields, 'blur_radius', 5)!);
    final out = <ui.Image>[];
    for (final img in buffer) {
      out.add(await renderToImage(img.width, img.height, (canvas) {
        // saveLayer 确保模糊不越界污染；Pillow 语义为整图高斯模糊
        canvas
          ..saveLayer(
            ui.Rect.fromLTWH(
                0, 0, img.width.toDouble(), img.height.toDouble()),
            ui.Paint(),
          )
          ..drawImage(
            img,
            ui.Offset.zero,
            ui.Paint()
              ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal,
                  radius > 0 ? radius : 0.001),
          )
          ..restore();
      }));
    }
    return out;
  }
}

class TrimProcessor extends Processor {
  const TrimProcessor();

  @override
  String get name => 'trim';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final left = getBool(node.fields, 'trim_left', true)!;
    final right = getBool(node.fields, 'trim_right', true)!;
    final top = getBool(node.fields, 'trim_top', true)!;
    final bottom = getBool(node.fields, 'trim_bottom', true)!;

    final out = <ui.Image>[];
    for (final img in buffer) {
      final bbox = await _foregroundBbox(img);
      final x = left ? bbox.$1 : 0;
      final y = top ? bbox.$2 : 0;
      final w = ((right ? bbox.$3 : img.width) - x).clamp(1, img.width - x);
      final h = ((bottom ? bbox.$4 : img.height) - y).clamp(1, img.height - y);
      out.add(await renderToImage(w, h, (canvas) {
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(
              x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
          ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          ui.Paint()
            ..filterQuality = ui.FilterQuality.high
            ..isAntiAlias = true,
        );
      }));
    }
    return out;
  }

  /// 前景 bbox（含 alpha）：非背景色像素范围；背景色取左上角像素
  ///（03 §4.2「角落采样」；RGBA 精确匹配，容差留 Golden 校准）。
  /// 返回 (left, top, right, bottom)（右/底为 exclusive）。
  Future<(int, int, int, int)> _foregroundBbox(ui.Image img) async {
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return (0, 0, img.width, img.height);
    final pixels = data.buffer.asUint32List(); // RGBA 字节序的 32 位视图（作比较键）
    final bg = pixels[0];
    var left = img.width;
    var top = img.height;
    var right = -1;
    var bottom = -1;
    for (var y = 0; y < img.height; y++) {
      final row = y * img.width;
      for (var x = 0; x < img.width; x++) {
        if (pixels[row + x] != bg) {
          if (x < left) left = x;
          if (x > right) right = x;
          if (y < top) top = y;
          if (y > bottom) bottom = y;
        }
      }
    }
    if (right < left) return (0, 0, img.width, img.height); // 全背景
    return (left, top, right + 1, bottom + 1);
  }
}
