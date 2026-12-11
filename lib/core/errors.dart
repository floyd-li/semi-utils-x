// LensMark 类型化错误（02-architecture.md §11）。
// 各 Wave 按需追加错误类型。

/// 模板或表达式错误。
/// node/slot 由上层（PipelineExecutor/编辑器）捕获后补充定位；offset 为表达式内偏移。
class TemplateError implements Exception {
  const TemplateError(
    this.message, {
    this.node,
    this.slot,
    this.offset,
  });

  final String message;
  final String? node;
  final String? slot;
  final int? offset;

  @override
  String toString() =>
      'TemplateError: $message'
      '${node != null ? ' (node=$node' : ''}'
      '${node != null && slot != null ? ', slot=$slot' : ''}'
      '${node != null && offset != null ? ', offset=$offset' : ''}'
      '${node != null ? ')' : ''}';
}

/// EXIF 读取/归一化失败（文件损坏、格式不支持等）。
/// 渲染层语义（02 §11）：徽标「无拍摄信息」，继续渲染（变量走 default）。
class ExifError implements Exception {
  const ExifError(this.message, {this.filePath});

  final String message;
  final String? filePath;

  @override
  String toString() =>
      'ExifError: $message${filePath != null ? ' ($filePath)' : ''}';
}

/// 写出失败（权限/磁盘/已存在/取消——02 §11：重试 / 更换位置 / 跳过 / 取消）。
class OutputError implements Exception {
  const OutputError(this.kind, {this.path, this.message});

  final OutputErrorKind kind;
  final String? path;
  final String? message;

  @override
  String toString() =>
      'OutputError: $kind${path != null ? ' ($path)' : ''}'
      '${message != null ? ': $message' : ''}';
}

enum OutputErrorKind { permission, disk, exists, cancelled, io }
