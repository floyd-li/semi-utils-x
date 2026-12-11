// 表达式与模板渲染公共入口（W1 对外 API）。
// renderTemplate：整段文本先完成全部 {{ }} 求值（F6 语义），
// 去掉模板末尾单个换行（对齐 Jinja keep_trailing_newline=false）。

import '../errors.dart';
import 'expressions/env.dart';
import 'expressions/evaluator.dart';
import 'expressions/parser.dart';
import 'expressions/value.dart';

export '../errors.dart' show TemplateError;
export 'expressions/env.dart';
export 'expressions/parser.dart' show parseExpression;
export 'expressions/value.dart' show Undefined, jinjaStr, truthy;

/// 表达式长度上限（02 §9：≤ 1,024）。
const int maxExprChars = 1024;

/// 求值单个表达式（W1 测试/编辑器用；错误带 offset）。
Object? evaluate(String exprSrc, ExpressionEnv env) {
  if (exprSrc.length > maxExprChars) {
    throw TemplateError('表达式长度 ${exprSrc.length} > $maxExprChars');
  }
  return evalExpr(parseExpression(exprSrc), env);
}

/// 渲染整段模板文本：替换全部 {{ }} 后返回（单遍，值不再解析——防注入）。
String renderTemplate(String src, ExpressionEnv env) {
  final out = StringBuffer();
  var i = 0;
  while (i < src.length) {
    if (src[i] == '{' && i + 1 < src.length && src[i + 1] == '{') {
      final end = _findExprEnd(src, i);
      final exprSrc = src.substring(i + 2, end);
      if (exprSrc.length > maxExprChars) {
        throw TemplateError('表达式长度 ${exprSrc.length} > $maxExprChars',
            offset: i);
      }
      final value = evalExpr(parseExpression(exprSrc), env);
      out.write(jinjaStr(value));
      i = end + 2;
    } else if (src[i] == '{' &&
        i + 1 < src.length &&
        (src[i + 1] == '%' || src[i + 1] == '#')) {
      // 文法子集不含语句/注释块（S7：直接拒绝）
      throw TemplateError('不支持 Jinja 语句/注释块', offset: i);
    } else {
      out.write(src[i]);
      i++;
    }
  }
  var result = out.toString();
  if (src.endsWith('\n')) result = _dropOneTrailingNewline(result);
  return result;
}

/// 在 i+2 起找 }} 终点（字符串字面量内的 }} 不算结束）。
int _findExprEnd(String src, int i) {
  var j = i + 2;
  String? quote;
  while (j < src.length) {
    final c = src[j];
    if (quote != null) {
      if (c == r'\') {
        j += 2;
        continue;
      }
      if (c == quote) quote = null;
    } else if (c == "'" || c == '"') {
      quote = c;
    } else if (c == '}' && j + 1 < src.length && src[j + 1] == '}') {
      return j;
    }
    j++;
  }
  throw TemplateError('未终止的 {{', offset: i);
}

String _dropOneTrailingNewline(String s) {
  if (s.endsWith('\r\n')) return s.substring(0, s.length - 2);
  if (s.endsWith('\n') || s.endsWith('\r')) {
    return s.substring(0, s.length - 1);
  }
  return s;
}
