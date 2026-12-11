// 水印处理器：watermark / watermark_with_timestamp（原版 filters.py 复刻）。
// 布局常量与原版一致：bottom_margin 默认 12% 图高、槽高默认 30% 条高、
// middle_spacing 默认 5% 条高、delimiter_width 默认 0.3% 图宽、
// common_spacing = 2% 画布宽；右侧对齐 right_alignment（left 特例取 min）。

import 'dart:ui' as ui;

import '../../errors.dart';
import '../../template/model.dart';
import '../alignment.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../pipeline_executor.dart' show decodeImage;
import '../processor.dart';
import '../render_context.dart';
import 'text.dart';

class WatermarkProcessor extends Processor {
  const WatermarkProcessor();

  @override
  String get name => 'watermark';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    if (buffer.isEmpty) {
      throw const TemplateError('watermark 需要输入图');
    }
    final img = buffer[0];
    final f = node.fields;

    final color = getColor(f, 'color') ?? const ui.Color(0xFFFFFFFF);
    final delimiterColor =
        getColor(f, 'delimiter_color') ?? const ui.Color(0xFF000000);
    final delimiterWidth =
        getInt(f, 'delimiter_width', (img.width * 0.003).truncate())!;
    final leftMargin = (ctx.len(getInt(f, 'left_margin', 0)!)).round();
    final rightMargin = (ctx.len(getInt(f, 'right_margin', 0)!)).round();
    final topMargin = (ctx.len(getInt(f, 'top_margin', 0)!)).round();
    final bottomMargin =
        (getInt(f, 'bottom_margin', (img.height * 0.12).truncate())!);
    final middleSpacing =
        (getInt(f, 'middle_spacing', (bottomMargin * 0.05).truncate())!);
    final rightAlignment = parseAlignment(
        getStr(f, 'right_alignment'), AlignmentKind.end);

    // 槽位子节点（缺省槽 = 空白文本，保持布局稳定）
    final slotHeight = (bottomMargin * 0.3).truncate();
    final leftTop = await _renderSlot(ctx, f['left_top'], slotHeight);
    final leftBottom = await _renderSlot(ctx, f['left_bottom'], slotHeight);
    final rightTop = await _renderSlot(ctx, f['right_top'], slotHeight);
    final rightBottom = await _renderSlot(ctx, f['right_bottom'], slotHeight);

    final leftLogo = await _loadLogo(ctx, f['left_logo']);
    final rightLogo = await _loadLogo(ctx, f['right_logo']);
    final centerLogo = await _loadLogo(ctx, f['center_logo']);
    final centerLogoHeight = getInt(f, 'center_logo_height');

    final canvasWidth = img.width + leftMargin + rightMargin;
    final canvasHeight = img.height + topMargin + bottomMargin;
    final commonSpacing = (0.02 * canvasWidth).truncate();
    final footerStartY = topMargin + img.height;

    // 左 Logo：底部高度的正方形（原版 logo_size = canvas 高 - footer 起点）
    var leftLogoWidth = 0;
    ui.Image? scaledLeftLogo;
    if (leftLogo != null) {
      final logoSize = canvasHeight - footerStartY;
      scaledLeftLogo = await redrawImage(leftLogo, logoSize, logoSize);
      leftLogoWidth = logoSize;
    }

    // 中央 Logo：高度缩放（center_logo_height 缺省 = 底部高）保持宽高比
    ui.Image? scaledCenterLogo;
    if (centerLogo != null) {
      final logoHeight = centerLogoHeight ?? (canvasHeight - footerStartY);
      final w = (centerLogo.width * logoHeight / centerLogo.height).round();
      scaledCenterLogo = await redrawImage(centerLogo, w, logoHeight);
    }

    // 文本块布局（原版 elem_height / elem_margin 公式）
    final elemHeight = [
      leftTop.height + leftBottom.height,
      rightTop.height + rightBottom.height,
    ].reduce((a, b) => a > b ? a : b) + middleSpacing;
    final elemMargin = ((bottomMargin - elemHeight) / 2).round();

    // 右 Logo：elem_height 正方形（原版 logo_size = elem_height）
    ui.Image? scaledRightLogo;
    if (rightLogo != null) {
      scaledRightLogo = await redrawImage(rightLogo, elemHeight, elemHeight);
    }

    final lX = leftMargin + leftLogoWidth + commonSpacing;
    final rightContentEndX = canvasWidth - rightMargin;

    final bottomDistLt = elemMargin +
        leftBottom.height + middleSpacing + leftTop.height;
    final ltY = canvasHeight - bottomDistLt;
    final bottomDistLb = elemMargin + leftBottom.height;
    final lbY = canvasHeight - bottomDistLb;
    final rtY = (ltY + leftTop.height) - rightTop.height;
    var rtX = rightContentEndX - rightTop.width - commonSpacing;
    final rbY = (lbY + leftBottom.height) - rightBottom.height;
    var rbX = rightContentEndX - rightBottom.width - commonSpacing;
    if (rightAlignment == AlignmentKind.start) {
      rtX = rbX = [rtX, rbX].reduce((a, b) => a < b ? a : b);
    }

    return [
      await renderToImage(canvasWidth, canvasHeight, (canvas) {
        // 底色画布 + 主图
        canvas
          ..drawRect(
            ui.Rect.fromLTWH(
                0, 0, canvasWidth.toDouble(), canvasHeight.toDouble()),
            ui.Paint()..color = color,
          )
          ..drawImage(img, ui.Offset(leftMargin.toDouble(), topMargin.toDouble()),
              ui.Paint());
        // 左 Logo
        if (scaledLeftLogo != null) {
          canvas.drawImage(scaledLeftLogo,
              ui.Offset(leftMargin.toDouble(), footerStartY.toDouble()),
              ui.Paint());
        }
        // 中央 Logo（底部区垂直居中）
        if (scaledCenterLogo != null) {
          final cx = (canvasWidth - scaledCenterLogo.width) ~/ 2;
          final cy = footerStartY +
              ((canvasHeight - footerStartY) - scaledCenterLogo.height) ~/ 2;
          canvas.drawImage(
              scaledCenterLogo, ui.Offset(cx.toDouble(), cy.toDouble()),
              ui.Paint());
        }
        // 四文本槽
        canvas
          ..drawImage(leftTop, ui.Offset(lX.toDouble(), ltY.toDouble()), ui.Paint())
          ..drawImage(
              leftBottom, ui.Offset(lX.toDouble(), lbY.toDouble()), ui.Paint())
          ..drawImage(
              rightTop, ui.Offset(rtX.toDouble(), rtY.toDouble()), ui.Paint())
          ..drawImage(rightBottom,
              ui.Offset(rbX.toDouble(), rbY.toDouble()), ui.Paint());
        // 右 Logo + 分隔线（原版公式）
        if (scaledRightLogo != null) {
          final logoSize = elemHeight;
          final delimiterX = canvasWidth -
              rightMargin -
              [rightTop.width, rightBottom.width].reduce((a, b) => a > b ? a : b) -
              2 * commonSpacing -
              delimiterWidth;
          final delimiterY =
              (footerStartY + elemMargin - logoSize * 0.05).roundToDouble();
          canvas
            ..drawRect(
              ui.Rect.fromLTWH(
                delimiterX.toDouble(),
                delimiterY,
                delimiterWidth.toDouble(),
                (logoSize * 1.1).roundToDouble(),
              ),
              ui.Paint()..color = delimiterColor,
            )
            ..drawImage(
              scaledRightLogo,
              ui.Offset((delimiterX - commonSpacing - logoSize).toDouble(),
                  (footerStartY + elemMargin).toDouble()),
              ui.Paint(),
            );
        }
      }),
    ];
  }
}

class WatermarkWithTimestampProcessor extends Processor {
  const WatermarkWithTimestampProcessor();

  @override
  String get name => 'watermark_with_timestamp';

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    if (buffer.isEmpty) {
      throw const TemplateError('watermark_with_timestamp 需要输入图');
    }
    final img = buffer[0];
    final f = node.fields;

    // height 缺省 2% 图高（03 §4.2）
    final height = getInt(f, 'height', (img.height * 0.02).truncate())!;
    const multi = MultiRichTextProcessor();
    final fields = <String, Object?>{...f, 'height': height};
    final textImages =
        await multi.process(ctx, ProcessorNode(fields), const []);
    if (textImages.isEmpty) return [img];
    final text = textImages[0];

    final textX = (img.width * 0.93).truncate() - text.width;
    final textY = (img.height * 0.95).truncate();
    return [
      await renderToImage(img.width, img.height, (canvas) {
        canvas
          ..drawImage(img, ui.Offset.zero, ui.Paint())
          ..drawImage(text, ui.Offset(textX.toDouble(), textY.toDouble()),
              ui.Paint());
      }),
    ];
  }
}

/// 渲染槽位子节点（子流水线递归；缺省为空白文本图）。
Future<ui.Image> _renderSlot(
  RenderContext ctx,
  Object? slot,
  int defaultHeight,
) async {
  if (slot is Map<String, Object?> || slot is Map) {
    final fields = Map<String, Object?>.from(slot as Map);
    fields['height'] ??= defaultHeight;
    final name = fields['processor_name'] as String?;
    final processor = ctx.processorLookup?.call(name ?? '');
    if (processor is Processor) {
      final out = await processor.process(ctx, ProcessorNode(fields), const []);
      if (out.isNotEmpty) return out[0];
    }
  }
  // 缺省：空白占位（原版对空槽生成空文本图，保证 height 参与 elem 计算）
  final blank = <String, Object?>{
    'processor_name': 'rich_text',
    'text': '',
    'height': defaultHeight,
  };
  return generateTextSegment(ctx, blank);
}

Future<ui.Image?> _loadLogo(RenderContext ctx, Object? path) async {
  if (path is! String || path.isEmpty) return null;
  final bytes = await ctx.imageResolver(path);
  if (bytes == null) return null;
  return decodeImage(bytes);
}
