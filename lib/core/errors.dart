// LensMark 类型化错误（02-architecture.md §11）。
// 各 Wave 按需追加错误类型；W1 仅 TemplateError（表达式/模板层）。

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
