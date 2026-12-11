// 处理器基类与注册表（02 §2：新增处理器仅改 processors/ + 注册表）。

import 'dart:ui' as ui;

import '../template/model.dart';
import 'render_context.dart';

/// 处理器：输入缓冲区图像列表 → 输出图像列表（03 §4.4 语义）。
abstract class Processor {
  const Processor();

  /// 注册名（processor_name，17 个之一）。
  String get name;

  /// Merger 类别（决定无 select 时的缓冲区收集语义，02 §4.1）。
  bool get isMerger => false;

  /// 执行（参数宽容转换见 param_util.dart）。
  Future<List<ui.Image>> process(
    RenderContext ctx,
    ProcessorNode node,
    List<ui.Image> buffer,
  );
}

/// 处理器注册表（PipelineExecutor 按名分发）。
class ProcessorRegistry {
  const ProcessorRegistry(this.processors);

  final List<Processor> processors;

  Processor? byName(String name) {
    for (final p in processors) {
      if (p.name == name) return p;
    }
    return null;
  }
}
