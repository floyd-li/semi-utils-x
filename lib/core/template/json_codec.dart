// 模板 JSON 编解码（03 §2：原版数据模型，参数保持动态 Map）。
// 职责边界：只做 JSON 结构 ↔ 领域模型；结构合法性（节点数/处理器名/路径）
// 归 Validator。round-trip 语义等价（保插入序）。

import 'dart:convert';

import '../errors.dart';
import 'model.dart';

class TemplateJsonCodec {
  const TemplateJsonCodec();

  /// 解析模板 JSON 文本（求值前的原始模板或求值后的节点数组）。
  Template decode(String jsonText) {
    Object? data;
    try {
      data = jsonDecode(jsonText);
    } on FormatException catch (e) {
      throw TemplateError('模板不是合法 JSON: ${e.message}');
    }
    if (data is! List) {
      throw TemplateError('模板顶层必须是数组，得到 ${data.runtimeType}');
    }
    if (data.isEmpty) {
      throw const TemplateError('模板至少 1 个节点');
    }
    final nodes = <ProcessorNode>[
      for (final n in data)
        if (n is Map<String, Object?>)
          ProcessorNode(n)
        else if (n is Map)
          ProcessorNode(Map<String, Object?>.from(n))
        else
          throw TemplateError('模板节点必须是对象，得到 ${n.runtimeType}'),
    ];
    return Template(nodes);
  }

  /// 编码为 JSON 文本（紧凑、键序保持插入序；`x` 扩展键随 fields 透传）。
  String encode(Template template) =>
      const JsonEncoder().convert([for (final n in template.nodes) n.fields]);
}
