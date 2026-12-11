// PipelineExecutor：复刻原版 start_process 执行语义（02 §4.1 / core.py:293-329）。
// 语义要点：
//  - all_buffer[0] = 输入图（列表语义：all_buffer 是「图像列表」的列表）
//  - 节点有 select：flatten(all_buffer[i] for i in select)
//  - 非 merger 无 select：继承上一节点输出
//  - merger 无 select：收集自上一个 merger 之后的全部输出（含输入图）
//  - 最终输出 = 最后节点缓冲区第 0 张

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../errors.dart';
import '../template/model.dart';
import 'processor.dart';
import 'render_context.dart';

class PipelineExecutor {
  const PipelineExecutor(this.registry);

  final ProcessorRegistry registry;

  /// 执行模板（求值后的节点数组）。
  /// [inputImage] 为输入照片（all_buffer[0]；可空——纯生成器模板）。
  Future<ui.Image> run(
    Template template,
    RenderRequest request, {
    ui.Image? inputImage,
  }) async {
    final ctx = RenderContext(
      exif: request.exif,
      imageResolver: request.imageResolver,
      fonts: request.fonts,
      scale: request.scale,
      filePath: request.filePath,
      processorLookup: registry.byName,
    );

    var output = <ui.Image>[?inputImage];
    final allBuffer = <List<ui.Image>>[output];
    var lastMergerIdx = -1;

    for (var idx = 0; idx < template.nodes.length; idx++) {
      final node = template.nodes[idx];
      final processor = registry.byName(node.processorName ?? '');
      if (processor == null) {
        throw TemplateError("Processor '${node.processorName}' not found",
            node: '#$idx');
      }

      List<ui.Image> nodeBuffer;
      final select = _parseSelect(node.fields['select']);
      if (select != null) {
        nodeBuffer = [
          for (final i in select)
            ..._bufferAt(allBuffer, i, idx, node),
        ];
      } else if (!processor.isMerger) {
        nodeBuffer = output;
      } else {
        nodeBuffer = [
          for (var k = lastMergerIdx + 1; k <= idx; k++)
            ...allBuffer[k],
        ];
        lastMergerIdx = idx;
      }

      final result = await processor.process(ctx, node, nodeBuffer);
      output = result;
      allBuffer.add(result);
    }

    if (output.isEmpty) {
      throw const TemplateError('流水线无输出（最后节点缓冲区为空）');
    }
    return output[0];
  }
}

/// select 参数宽容解析：字符串（JSON 数组）或已是数组。
List<int>? _parseSelect(Object? raw) {
  if (raw == null) return null;
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) return [for (final e in decoded) e as int];
    } on FormatException {
      // 非法 select 交给运行时错误（03 §3.3 错误带位置）
      rethrow;
    }
    return null;
  }
  if (raw is List) return [for (final e in raw) e as int];
  return null;
}

List<ui.Image> _bufferAt(
  List<List<ui.Image>> allBuffer,
  int i,
  int idx,
  ProcessorNode node,
) {
  if (i < 0 || i >= allBuffer.length) {
    throw TemplateError(
      'select 下标 $i 越界（当前 all_buffer 长度 ${allBuffer.length}）',
      node: '#$idx',
    );
  }
  return allBuffer[i];
}

/// 便捷：从字节解码图像（处理器的通用入口，导出/预览共用）。
Future<ui.Image> decodeImage(Uint8List bytes, {int? targetWidth}) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: targetWidth,
  );
  final frame = await codec.getNextFrame();
  return frame.image;
}
