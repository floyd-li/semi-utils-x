// 模板导入校验器（02 §9 / 03 §2 规则；S7 spike 验证 33/33）。
// 规则：顶层数组 1..50 节点；processor_name ∈ 17 个注册表；
// 路径参数（font_path/path/Logo 槽位）拒绝绝对/盘符/.. 段；
// text ≤ 2000 字符；select/offsets/offset/weights 为非负数字列表；
// 文件 ≤ 1MB、UTF-8；表达式长度 ≤ 1024；`x` 扩展键跳过（前向兼容）。

import 'dart:convert';

class Violation {
  const Violation(this.rule, this.detail);

  final String rule;
  final String detail;

  @override
  String toString() => '$rule ($detail)';
}

class TemplateValidator {
  const TemplateValidator();

  static const int maxFileBytes = 1024 * 1024;
  static const int maxNodes = 50;
  static const int maxTextChars = 2000;
  static const int maxExprChars = 1024;

  static const Set<String> processors = {
    'alignment', 'blur', 'concat', 'crop', 'gradient_color', 'image',
    'margin', 'margin_with_ratio', 'multi_rich_text', 'resize', 'rich_text',
    'rounded_corner', 'shadow', 'solid_color', 'trim', 'watermark',
    'watermark_with_timestamp',
  };

  static const Set<String> _pathKeys = {
    'font_path', 'path', 'left_logo', 'center_logo', 'right_logo',
  };

  static const Set<String> _jsonParamKeys = {
    'select', 'offsets', 'offset', 'weights',
  };

  /// 导入入口：校验原始文件字节。
  List<Violation> validateBytes(List<int> bytes) {
    if (bytes.length > maxFileBytes) {
      return [Violation('file/size', '${bytes.length} bytes > $maxFileBytes')];
    }
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      return const [Violation('file/encoding', '非 UTF-8')];
    }
    return validateText(text);
  }

  /// 校验模板文本（求值前的原始 JSON）。
  List<Violation> validateText(String text) {
    final violations = <Violation>[];
    Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException catch (e) {
      return [Violation('json/parse', e.message)];
    }
    if (data is! List) {
      return [Violation('json/top', '顶层必须是数组，得到 ${data.runtimeType}')];
    }
    if (data.isEmpty) {
      return const [Violation('json/empty', '至少 1 个节点')];
    }
    if (data.length > maxNodes) {
      violations.add(Violation('nodes/count', '${data.length} > $maxNodes'));
    }
    for (var i = 0; i < data.length; i++) {
      final n = data[i];
      if (n is! Map) {
        violations.add(Violation('node/type', '#$i 不是对象'));
        continue;
      }
      final pn = n['processor_name'];
      if (pn is! String || !processors.contains(pn)) {
        violations
            .add(Violation('node/processor', '#$i processor_name 缺失或未注册: $pn'));
      }
      _walk(n, '#$i', violations);
    }
    violations.addAll(_exprLengthViolations(text));
    return violations;
  }

  void _walk(Object? value, String path, List<Violation> violations) {
    if (value is Map) {
      value.forEach((k, child) {
        if (k == 'x') return; // 扩展命名空间：跳过（前向兼容）
        if (k is! String) return;
        if (_pathKeys.contains(k) &&
            child is String &&
            !child.contains('{{')) {
          final problem = _pathProblem(child);
          if (problem != null) {
            violations.add(Violation('path/$k', '$path $problem: $child'));
          }
        }
        if (k == 'text' && child is String && child.length > maxTextChars) {
          violations.add(
              Violation('text/length', '$path text ${child.length} > $maxTextChars'));
        }
        if (_jsonParamKeys.contains(k) && child is String) {
          violations.addAll(_jsonParamCheck(k, child, path));
        }
        _walk(child, '$path.$k', violations);
      });
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        _walk(value[i], '$path[$i]', violations);
      }
    }
  }

  /// 二次解析字段校验（03 §2：select/offsets/offset/weights 是
  /// 「求值后再解析一次的 JSON 字符串」）：
  /// - 含 {{ 的表达式值跳过静态校验（合法性由求值后的运行时保障）
  /// - select：非负整数列表（负索引无运行时语义，静态拒绝）
  /// - weights / offset / offsets：数字列表（允许负值，原版模板实测使用）
  List<Violation> _jsonParamCheck(String key, String raw, String path) {
    if (raw.contains('{{')) return const [];
    try {
      final data = jsonDecode(raw);
      if (key == 'select') {
        if (!_isNonNegIntList(data)) {
          return [Violation('param/$key', '$path 非非负整数列表: $raw')];
        }
      } else {
        if (!_isNumericTree(data)) {
          return [Violation('param/$key', '$path 含非数字: $raw')];
        }
      }
    } on FormatException {
      return [Violation('param/$key', '$path 非法 JSON: $raw')];
    }
    return const [];
  }

  bool _isNonNegIntList(Object? v) {
    if (v is! List) return false;
    return v.every((e) => e is int && e >= 0);
  }

  bool _isNumericTree(Object? v) {
    if (v is List) return v.every(_isNumericTree);
    return v is num;
  }

  String? _pathProblem(String raw) {
    final s = raw.replaceAll(r'\', '/');
    if (s.startsWith('/')) return '绝对路径';
    if (RegExp(r'^[A-Za-z]:').hasMatch(s)) return '盘符路径';
    if (s.split('/').contains('..')) return '含 .. 段';
    return null;
  }

  List<Violation> _exprLengthViolations(String text) {
    final violations = <Violation>[];
    var i = 0;
    while (true) {
      final start = text.indexOf('{{', i);
      if (start < 0) break;
      final end = text.indexOf('}}', start + 2);
      if (end < 0) break;
      if (end - start - 2 > maxExprChars) {
        violations.add(Violation(
            'expr/length', '偏移 $start 长度 ${end - start - 2} > $maxExprChars'));
      }
      i = end + 2;
    }
    return violations;
  }
}
