// 合并处理器：alignment / concat（原版 mergers.py 复刻）。
// alignment：最大宽高画布叠放；offsets 取负（原版语义）；weights 升序重排。
// concat：horizontal/vertical 拼接（diagonal/radial 落 vertical，复刻原版实现）；
// alignment 决定非拼接轴的对齐。

import 'dart:convert';
import 'dart:ui' as ui;

import '../../template/model.dart';
import '../alignment.dart';
import '../canvas.dart';
import '../param_util.dart';
import '../processor.dart';
import '../render_context.dart';

class AlignmentProcessor extends Processor {
  const AlignmentProcessor();

  @override
  String get name => 'alignment';

  @override
  bool get isMerger => true;

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    if (buffer.isEmpty) return const [];
    final hAlign = parseAlignment(
        getStr(node.fields, 'horizontal_alignment'), AlignmentKind.center);
    final vAlign = parseAlignment(
        getStr(node.fields, 'vertical_alignment'), AlignmentKind.center);
    final background = getColor(node.fields, 'background') ??
        const ui.Color(0x00000000); // 默认透明
    final offsets = _offsets(node.fields, ctx.scale);
    final weights = _weights(node.fields);

    // weights 升序重排（原版 sorted(key=weights, reverse=False)）
    var ordered = buffer;
    if (weights != null && weights.isNotEmpty) {
      final padded = [
        ...weights,
        ...List.filled(buffer.length - weights.length, 0),
      ];
      final indexed = [
        for (var i = 0; i < buffer.length; i++) (padded[i], i),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      ordered = [for (final e in indexed) buffer[e.$2]];
    }

    final maxW = [for (final img in ordered) img.width].reduce((a, b) => a > b ? a : b);
    final maxH = [for (final img in ordered) img.height].reduce((a, b) => a > b ? a : b);
    final canvas = await renderToImage(maxW, maxH, (canvas) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, maxW.toDouble(), maxH.toDouble()),
        ui.Paint()..color = background,
      );
      for (var i = 0; i < ordered.length; i++) {
        final img = ordered[i];
        var x = calcAlignmentOffset(img.width, maxW, hAlign).toDouble();
        var y = calcAlignmentOffset(img.height, maxH, vAlign).toDouble();
        // 原版：offsets 取负
        if (offsets != null && i < offsets.length) {
          x -= offsets[i][0];
          y -= offsets[i][1];
        }
        canvas.drawImage(img, ui.Offset(x, y), ui.Paint());
      }
    });
    return [canvas];
  }
}

class ConcatProcessor extends Processor {
  const ConcatProcessor();

  @override
  String get name => 'concat';

  @override
  bool get isMerger => true;

  @override
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  ) async {
    if (buffer.isEmpty) return const [];
    final align = parseAlignment(
        getStr(node.fields, 'alignment'), AlignmentKind.end);
    final direction =
        (getStr(node.fields, 'direction', 'horizontal') ?? '').toLowerCase();
    final spacing = ctx.len(getInt(node.fields, 'spacing', 10)!);
    final background = getColor(node.fields, 'background') ??
        const ui.Color(0x00000000);

    final isHorizontal = direction == 'horizontal';
    // diagonal/radial 原版落 vertical 分支，复刻
    final maxW = [for (final img in buffer) img.width].reduce((a, b) => a > b ? a : b);
    final maxH = [for (final img in buffer) img.height].reduce((a, b) => a > b ? a : b);
    final totalW = isHorizontal
        ? buffer.fold<int>(0, (sum, img) => sum + img.width) +
            (spacing * (buffer.length - 1)).round()
        : maxW;
    final totalH = isHorizontal
        ? maxH
        : buffer.fold<int>(0, (sum, img) => sum + img.height) +
            (spacing * (buffer.length - 1)).round();

    final canvas = await renderToImage(totalW, totalH, (canvas) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, totalW.toDouble(), totalH.toDouble()),
        ui.Paint()..color = background,
      );
      var pos = 0.0;
      for (final img in buffer) {
        if (isHorizontal) {
          final y = calcAlignmentOffset(img.height, maxH, align).toDouble();
          canvas.drawImage(img, ui.Offset(pos, y), ui.Paint());
          pos += img.width + spacing;
        } else {
          final x = calcAlignmentOffset(img.width, maxW, align).toDouble();
          canvas.drawImage(img, ui.Offset(x, pos), ui.Paint());
          pos += img.height + spacing;
        }
      }
    });
    return [canvas];
  }
}

/// offsets 解析（JSON 字符串或列表；含 {{ 的由求值保证已展开）+ scale。
List<List<double>>? _offsets(Map<String, Object?> fields, double scale) {
  final raw = fields['offsets'];
  List<dynamic>? list;
  if (raw is String && raw.trim().isNotEmpty && !raw.contains('{{')) {
    try {
      list = _tryJsonDecode(raw) as List<dynamic>?;
    } on FormatException {
      return null;
    }
  } else if (raw is List) {
    list = raw;
  }
  if (list == null || list.isEmpty) return null;
  return [
    for (final o in list)
      if (o is List && o.length >= 2)
        [
          (o[0] is num ? (o[0] as num).toDouble() : 0.0) * scale,
          (o[1] is num ? (o[1] as num).toDouble() : 0.0) * scale,
        ],
  ];
}

List<double>? _weights(Map<String, Object?> fields) {
  final raw = fields['weights'];
  List<dynamic>? list;
  if (raw is String && raw.trim().isNotEmpty && !raw.contains('{{')) {
    try {
      list = _tryJsonDecode(raw) as List<dynamic>?;
    } on FormatException {
      return null;
    }
  } else if (raw is List) {
    list = raw;
  }
  if (list == null || list.isEmpty) return null;
  return [
    for (final w in list)
      if (w is num) w.toDouble(),
  ];
}

dynamic _tryJsonDecode(String raw) => jsonDecode(raw);
