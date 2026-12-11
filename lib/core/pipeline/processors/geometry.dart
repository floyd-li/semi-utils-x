// 几何处理器：resize / crop / margin / margin_with_ratio（03 §4.2）。

import 'dart:convert';
import 'dart:ui' as ui;

import '../../template/model.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../processor.dart';
import '../render_context.dart';

class ResizeProcessor extends Processor {
  const ResizeProcessor();

  @override
  String get name => 'resize';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final out = <ui.Image>[];
    for (final img in buffer) {
      // 比率模式：作用于当前图（预览时输入已按解码级缩放，比率结果不再乘 ctx.scale）
      final scaleParam = getNum(node.fields, 'scale');
      var targetW = getInt(node.fields, 'width');
      var targetH = getInt(node.fields, 'height');
      var fromRatio = false;
      if (scaleParam != null) {
        targetW = (img.width * scaleParam).round();
        targetH = (img.height * scaleParam).round();
        fromRatio = true;
      }
      final w0 = targetW == null || targetW == 0 ? null : targetW;
      final h0 = targetH == null || targetH == 0 ? null : targetH;
      if (w0 == null && h0 == null) {
        out.add(img);
        continue;
      }
      // 绝对参数乘 ctx.scale（02 §4.1）；只约束一边时保持宽高比
      int w;
      int h;
      if (w0 != null && h0 != null) {
        w = (fromRatio ? w0 : ctx.len(w0)).round();
        h = (fromRatio ? h0 : ctx.len(h0)).round();
      } else if (w0 != null) {
        w = (fromRatio ? w0 : ctx.len(w0)).round();
        h = (img.height * w / img.width).round();
      } else {
        h = (fromRatio ? h0! : ctx.len(h0!)).round();
        w = (img.width * h / img.height).round();
      }
      out.add(await redrawImage(img, w, h));
    }
    return out;
  }
}

class CropProcessor extends Processor {
  const CropProcessor();

  @override
  String get name => 'crop';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final out = <ui.Image>[];
    for (final img in buffer) {
      final cropW = getInt(node.fields, 'width', 0)!;
      final cropH = getInt(node.fields, 'height', 0)!;
      final targetW = cropW == 0 ? img.width : (ctx.len(cropW)).round();
      final targetH = cropH == 0 ? img.height : (ctx.len(cropH)).round();
      final offset = _offset(node.fields);
      // 默认居中；偏移后夹取到边界（03 §4.2）
      var x = ((img.width - targetW) / 2).round();
      var y = ((img.height - targetH) / 2).round();
      if (offset != null) {
        x += (ctx.len(offset[0])).round();
        y += (ctx.len(offset[1])).round();
      }
      x = x.clamp(0, img.width - targetW < 0 ? 0 : img.width - targetW);
      y = y.clamp(0, img.height - targetH < 0 ? 0 : img.height - targetH);
      out.add(await renderToImage(targetW, targetH, (canvas) {
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(x.toDouble(), y.toDouble(),
              targetW.toDouble(), targetH.toDouble()),
          ui.Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
          ui.Paint()
            ..filterQuality = ui.FilterQuality.high
            ..isAntiAlias = true,
        );
      }));
    }
    return out;
  }
}

List<int>? _offset(Map<String, Object?> fields) {
  final raw = fields['offset'];
  if (raw is List && raw.length >= 2) {
    return [raw[0] as int, raw[1] as int];
  }
  if (raw is String && raw.trim().isNotEmpty) {
    final decoded = jsonDecode(raw);
    if (decoded is List && decoded.length >= 2) {
      return [decoded[0] as int, decoded[1] as int];
    }
  }
  return null;
}

class MarginProcessor extends Processor {
  const MarginProcessor();

  @override
  String get name => 'margin';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final left = ctx.len(getInt(node.fields, 'left_margin', 0)!);
    final right = ctx.len(getInt(node.fields, 'right_margin', 0)!);
    final top = ctx.len(getInt(node.fields, 'top_margin', 0)!);
    final bottom = ctx.len(getInt(node.fields, 'bottom_margin', 0)!);
    final color =
        getColor(node.fields, 'margin_color') ?? const ui.Color(0xFFFFFFFF);

    final out = <ui.Image>[];
    for (final img in buffer) {
      final w = (left + img.width + right).round();
      final h = (top + img.height + bottom).round();
      out.add(await renderToImage(w, h, (canvas) {
        canvas
          ..drawRect(
            ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
            ui.Paint()..color = color,
          )
          ..drawImage(img, ui.Offset(left, top), ui.Paint());
      }));
    }
    return out;
  }
}

class MarginWithRatioProcessor extends Processor {
  const MarginWithRatioProcessor();

  @override
  String get name => 'margin_with_ratio';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    // 目标宽高比：ratio "w:h" 或缺省取 EXIF 原始宽高比（03 §4.2）
    var ratioW = 3.0;
    var ratioH = 2.0;
    final ratio = getStr(node.fields, 'ratio');
    if (ratio != null && ratio.contains(':')) {
      final parts = ratio.split(':');
      final w = double.tryParse(parts[0].trim());
      final h = double.tryParse(parts[1].trim());
      if (w != null && h != null && w > 0 && h > 0) {
        ratioW = w;
        ratioH = h;
      }
    } else {
      final exifW = double.tryParse(ctx.exif['ImageWidth'] ?? '');
      final exifH = double.tryParse(ctx.exif['ImageHeight'] ?? '');
      if (exifW != null && exifH != null && exifW > 0 && exifH > 0) {
        ratioW = exifW;
        ratioH = exifH;
      }
    }
    final color =
        getColor(node.fields, 'margin_color') ?? const ui.Color(0xFFFFFFFF);

    final out = <ui.Image>[];
    for (final img in buffer) {
      // 居中补齐到目标比例（宽或高不够的一侧补 margin）
      final targetRatio = ratioW / ratioH;
      var w = img.width.toDouble();
      var h = img.height.toDouble();
      if (w / h < targetRatio) {
        w = (h * targetRatio).roundToDouble();
      } else {
        h = (w / targetRatio).roundToDouble();
      }
      final nw = w.round();
      final nh = h.round();
      out.add(await renderToImage(nw, nh, (canvas) {
        canvas
          ..drawRect(
            ui.Rect.fromLTWH(0, 0, nw.toDouble(), nh.toDouble()),
            ui.Paint()..color = color,
          )
          ..drawImage(
            img,
            ui.Offset(((nw - img.width) / 2).roundToDouble(),
                ((nh - img.height) / 2).roundToDouble()),
            ui.Paint(),
          );
      }));
    }
    return out;
  }
}
