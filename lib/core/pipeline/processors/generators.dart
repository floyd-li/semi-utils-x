// 生成器处理器：solid_color / gradient_color / image（03 §4.1）。
// 语义：替换缓冲区为生成结果（输入图被忽略）。

import 'dart:ui' as ui;

import '../../template/model.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../pipeline_executor.dart' show decodeImage;
import '../processor.dart';
import '../render_context.dart';

class SolidColorProcessor extends Processor {
  const SolidColorProcessor();

  @override
  String get name => 'solid_color';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final w = getInt(node.fields, 'width', 0)!;
    final h = getInt(node.fields, 'height', 0)!;
    final color = getColor(node.fields, 'color') ??
        const ui.Color(0xFFFFFFFF);
    final img = await renderToImage(
      (ctx.len(w)).round(),
      (ctx.len(h)).round(),
      (canvas) => canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, ctx.len(w), ctx.len(h)),
        ui.Paint()..color = color,
      ),
    );
    return [img];
  }
}

/// 缓动（03 §4.1：interpolate_method）。
double ease(String method, double t) {
  switch (method) {
    case 'ease_in':
      return t * t;
    case 'ease_out':
      return 1 - (1 - t) * (1 - t);
    case 'ease_in_out':
      return t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t);
    default:
      return t;
  }
}

class GradientColorProcessor extends Processor {
  const GradientColorProcessor();

  @override
  String get name => 'gradient_color';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final w = (ctx.len(getInt(node.fields, 'width', 0)!)).round();
    final h = (ctx.len(getInt(node.fields, 'height', 0)!)).round();
    final start = getColor(node.fields, 'start_color') ??
        const ui.Color(0xFF000000);
    final end =
        getColor(node.fields, 'end_color') ?? const ui.Color(0xFFFFFFFF);
    final direction = (getStr(node.fields, 'direction', 'horizontal') ?? '')
        .trim()
        .toLowerCase();
    final method = (getStr(node.fields, 'interpolate_method', 'linear') ?? '')
        .trim()
        .toLowerCase();

    final img = await renderToImage(w, h, (canvas) {
      final rect = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
      // 多 stops 采样缓动曲线：位置 t_i 处颜色 = lerp(start,end,ease(t_i))
      const steps = 64;
      final colors = <ui.Color>[];
      final stops = <double>[];
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        colors.add(_lerpColor(start, end, ease(method, t)));
        stops.add(t);
      }
      final ui.Gradient gradient;
      switch (direction) {
        case 'vertical':
          gradient = ui.Gradient.linear(
            ui.Offset.zero,
            ui.Offset(0, h.toDouble()),
            colors,
            stops,
          );
        case 'diagonal':
          gradient = ui.Gradient.linear(
            ui.Offset.zero,
            ui.Offset(w.toDouble(), h.toDouble()),
            colors,
            stops,
          );
        case 'radial':
          gradient = ui.Gradient.radial(
            ui.Offset(w / 2, h / 2),
            (w + h) / 2,
            colors,
            stops,
          );
        default: // horizontal
          gradient = ui.Gradient.linear(
            ui.Offset.zero,
            ui.Offset(w.toDouble(), 0),
            colors,
            stops,
          );
      }
      canvas.drawRect(rect, ui.Paint()..shader = gradient);
    });
    return [img];
  }
}

class ImageProcessor extends Processor {
  const ImageProcessor();

  @override
  String get name => 'image';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final rawPath = node.fields['path'];
    final paths = <String>[
      if (rawPath is String && rawPath.isNotEmpty) rawPath,
      if (rawPath is List) for (final p in rawPath) p.toString(),
    ];
    final images = <ui.Image>[];
    for (final path in paths) {
      final bytes = await ctx.imageResolver(path);
      if (bytes == null) continue;
      var img = await decodeImage(bytes);
      // 预览一致性：Logo/外链图尺寸跟随 scale（布局长度已乘 scale）
      if (ctx.scale != 1.0) {
        final w = (img.width * ctx.scale).round();
        final h = (img.height * ctx.scale).round();
        img = await redrawImage(img, w, h);
      }
      images.add(img);
    }
    return images;
  }
}

ui.Color _lerpColor(ui.Color a, ui.Color b, double t) {
  return ui.Color.fromARGB(
    _lerp(a.a, b.a, t),
    _lerp(a.r, b.r, t),
    _lerp(a.g, b.g, t),
    _lerp(a.b, b.b, t),
  );
}

int _lerp(double a, double b, double t) =>
    ((a + (b - a) * t) * 255.0).round().clamp(0, 255);
