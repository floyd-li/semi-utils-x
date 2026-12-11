// 模板领域模型（03-template-schema.md §1/§2）。
// 原则：参数保持动态 Map——兼容原版 JSON 的开放键空间，不引入代码生成。

/// 处理器节点：`processor_name` + 任意参数（含槽位子对象与 `x` 扩展键）。
class ProcessorNode {
  const ProcessorNode(this.fields);

  /// 原始字段（保持插入序，round-trip 语义等价的基础）。
  final Map<String, Object?> fields;

  String? get processorName => fields['processor_name'] as String?;

  /// 槽位键（watermark 族处理器用）：left_top / right_logo / …
  Map<String, Object?> get slots => const {};
}

/// 模板 = 处理器节点数组（1..50 节点，Validator 负责结构校验）。
class Template {
  const Template(this.nodes);

  final List<ProcessorNode> nodes;

  static Template empty() => const Template([]);
}
