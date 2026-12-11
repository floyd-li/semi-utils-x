// 文本处理器：rich_text / multi_rich_text（原版 generators.py 复刻）。
// 语义：以 512pt 基础字号排版 → 可选 trim（上下裁切）→ 缩放到 height
// （粗体 ×1.13）；空文本用空格占位。multi 为各段生成后 concat
// （alignment = text_alignment，spacing = text_spacing）。

import 'dart:ui' as ui;

import '../../fonts/font_alias.dart';
import '../../template/model.dart';
import '../alignment.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../processor.dart';
import '../render_context.dart';
import 'mergers.dart';

const double baseFontSize = 512;

class RichTextProcessor extends Processor {
  const RichTextProcessor();

  @override
  String get name => 'rich_text';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    return [await generateTextSegment(ctx, node.fields)];
  }
}

/// 单段文本生成（watermark 槽位复用；fields 为槽位字段）。
Future<ui.Image> generateTextSegment(
  RenderContext ctx,
  Map<String, Object?> fields,
) async {
  final text = getStr(fields, 'text') ?? '';
  final family = resolveFontFamily(getStr(fields, 'font_path') ?? '');
  final heightParam = getInt(fields, 'height', 100)!;
  final isBold = getBool(fields, 'is_bold', false)!;
  final color = getColor(fields, 'color') ?? const ui.Color(0xFF000000);
  final doTrim = getBool(fields, 'trim', false)!;

  // 1) 512pt 基础排版（空文本 → 单空格，原版语义）
  final layoutText = text.isEmpty ? ' ' : text;
  final paragraph = _layout(layoutText, family, color);
  final textW = paragraph.maxIntrinsicWidth.ceil();
  final textH = paragraph.height.ceil();

  // 2) 画到透明离屏
  var img = await renderToImage(
    textW,
    textH,
    (canvas) => canvas.drawParagraph(paragraph, ui.Offset.zero),
  );

  // 3) 可选 trim（仅上下，原版 TextSegment.trim → trim_top/bottom）
  if (doTrim) {
    img = await _trimVertical(img);
  }

  // 4) 缩放到 height（粗体 ×1.13；height 乘 scale）
  final targetH = (ctx.len(heightParam) * (isBold ? 1.13 : 1.0)).truncate();
  if (img.height != targetH && targetH > 0) {
    final targetW = (img.width * targetH / img.height).round();
    img = await redrawImage(img, targetW, targetH);
  }
  return img;
}

ui.Paragraph _layout(String text, String family, ui.Color color) {
  final builder = ui.ParagraphBuilder(
    ui.ParagraphStyle(
      textAlign: ui.TextAlign.left,
      fontSize: baseFontSize,
      fontFamily: family,
      maxLines: 1,
    ),
  )
    ..pushStyle(
      ui.TextStyle(color: color, fontSize: baseFontSize, fontFamily: family),
    )
    ..addText(text);
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  return paragraph;
}

class MultiRichTextProcessor extends Processor {
  const MultiRichTextProcessor();

  @override
  String get name => 'multi_rich_text';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    final segments = node.fields['text_segments'];
    final height = getInt(node.fields, 'height', 100)!;
    final textAlignment =
        parseAlignmentOrNull(getStr(node.fields, 'text_alignment'));
    final textSpacing = getInt(node.fields, 'text_spacing');

    // 每段按统一 height 生成（原版 MultiRichText：segment.height = height）
    final images = <ui.Image>[];
    if (segments is List) {
      for (final seg in segments) {
        if (seg is Map<String, Object?>) {
          final fields = <String, Object?>{...seg, 'height': height};
          images.add(await generateTextSegment(ctx, fields));
        } else if (seg is Map) {
          final fields =
              <String, Object?>{...Map<String, Object?>.from(seg), 'height': height};
          images.add(await generateTextSegment(ctx, fields));
        }
      }
    }

    // concat（alignment = text_alignment（缺省 end），spacing = text_spacing）
    const concat = ConcatProcessor();
    final concatNode = ProcessorNode({
      'alignment': textAlignment?.name,
      'spacing': textSpacing,
    });
    return concat.process(ctx, concatNode, images);
  }
}

/// 仅上下方向的 trim（TextSegment.trim 语义）。
Future<ui.Image> _trimVertical(ui.Image img) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) return img;
  final pixels = data.buffer.asUint32List();
  final bg = pixels[0];
  var top = img.height;
  var bottom = -1;
  outer:
  for (var y = 0; y < img.height; y++) {
    final row = y * img.width;
    for (var x = 0; x < img.width; x++) {
      if (pixels[row + x] != bg) {
        top = y;
        break outer;
      }
    }
  }
  outer:
  for (var y = img.height - 1; y >= 0; y--) {
    final row = y * img.width;
    for (var x = 0; x < img.width; x++) {
      if (pixels[row + x] != bg) {
        bottom = y;
        break outer;
      }
    }
  }
  if (bottom <= top) return img; // 全背景/空
  final h = bottom - top + 1;
  return renderToImage(img.width, h, (canvas) {
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, top.toDouble(), img.width.toDouble(), h.toDouble()),
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), h.toDouble()),
      ui.Paint()
        ..filterQuality = ui.FilterQuality.high
        ..isAntiAlias = true,
    );
  });
}
