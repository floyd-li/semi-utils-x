// 渲染上下文：scale 感知 + 资源解析（02 §4）。
// 预览 scale < 1 时所有「长度」参数乘 scale（vw/vh 结果与绝对 px）；
// 导出 scale = 1。imageResolver/字体/处理器查找由上层注入（core 不做 asset/IO 依赖）。

import 'dart:typed_data';

import '../fonts/font_repository.dart';

/// 图片路径 → 字节的解析器（assets / 文件系统 / 用户目录由上层决定）。
typedef ImageBytesResolver = Future<Uint8List?> Function(String path);

/// 处理器查找（子流水线递归用，如 watermark 的槽位子节点）。
/// 返回 Object? 以避免 render_context ↔ processor 的循环 import；
/// 调用方（watermark）负责将其当作 Processor 使用。
typedef ProcessorLookup = Object? Function(String name);

class RenderContext {
  const RenderContext({
    required this.exif,
    required this.imageResolver,
    required this.fonts,
    this.scale = 1.0,
    this.filePath,
    this.processorLookup,
  });

  /// 归一化 EXIF（ExifReader 输出，exiftool 键名风格）。
  final Map<String, String> exif;

  /// 图片字节解析（image 处理器 / Logo 槽用）。
  final ImageBytesResolver imageResolver;

  final FontRepository fonts;

  /// 预览缩放（导出 = 1.0）。
  final double scale;

  /// 输入照片路径（模板变量 file_path 用）。
  final String? filePath;

  /// 处理器查找（子流水线递归；由 PipelineExecutor 注入）。
  final ProcessorLookup? processorLookup;

  /// 长度参数缩放（02 §4.1：预览时所有长度乘 scale）。
  double len(num px) => px * scale;
}

/// 渲染请求（PipelineExecutor 入口参数的聚合）。
class RenderRequest {
  const RenderRequest({
    required this.exif,
    required this.imageResolver,
    required this.fonts,
    this.scale = 1.0,
    this.filePath,
  });

  final Map<String, String> exif;
  final ImageBytesResolver imageResolver;
  final FontRepository fonts;
  final double scale;
  final String? filePath;
}
