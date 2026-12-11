// 表达式词法（03 §3.2 EBNF 的 token 集）。
// 支持：标识符/整数/浮点/字符串（' 与 "，\\ \' \" \n \t \r 转义）、括号、
// 方括号、逗号、点、管道、冒号、减号。错误抛 TemplateError（带偏移）。

import '../../errors.dart';

enum TokType {
  ident,
  intLit,
  floatLit,
  strLit,
  lparen,
  rparen,
  lbracket,
  rbracket,
  comma,
  dot,
  pipe,
  colon,
  minus,
  eof,
}

class Tok {
  const Tok(this.type, this.pos, [this.text, this.numValue]);

  final TokType type;
  final int pos;
  final String? text;
  final num? numValue;
}

List<Tok> lex(String src) {
  final toks = <Tok>[];
  var i = 0;
  while (i < src.length) {
    final c = src[i];
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      i++;
      continue;
    }
    switch (c) {
      case '(':
        toks.add(Tok(TokType.lparen, i));
        i++;
      case ')':
        toks.add(Tok(TokType.rparen, i));
        i++;
      case '[':
        toks.add(Tok(TokType.lbracket, i));
        i++;
      case ']':
        toks.add(Tok(TokType.rbracket, i));
        i++;
      case ',':
        toks.add(Tok(TokType.comma, i));
        i++;
      case '.':
        toks.add(Tok(TokType.dot, i));
        i++;
      case '|':
        toks.add(Tok(TokType.pipe, i));
        i++;
      case ':':
        toks.add(Tok(TokType.colon, i));
        i++;
      case '-':
        toks.add(Tok(TokType.minus, i));
        i++;
      default:
        i = _lexComplex(src, i, toks);
    }
  }
  toks.add(Tok(TokType.eof, i));
  return toks;
}

/// 处理字符串/数字/标识符；返回消费后的位置。
int _lexComplex(String src, int start, List<Tok> toks) {
  final c = src[start];
  if (c == "'" || c == '"') {
    return _lexString(src, start, toks);
  }
  if (RegExp(r'[0-9]').hasMatch(c)) {
    return _lexNumber(src, start, toks);
  }
  if (RegExp(r'[A-Za-z_]').hasMatch(c)) {
    var j = start;
    while (j < src.length && RegExp(r'[A-Za-z0-9_]').hasMatch(src[j])) {
      j++;
    }
    toks.add(Tok(TokType.ident, start, src.substring(start, j)));
    return j;
  }
  throw TemplateError('意外的字符 "$c"', offset: start);
}

int _lexString(String src, int start, List<Tok> toks) {
  final quote = src[start];
  final buf = StringBuffer();
  var i = start + 1;
  while (i < src.length && src[i] != quote) {
    if (src[i] == r'\') {
      i++;
      if (i >= src.length) {
        throw TemplateError('未终止的转义', offset: i);
      }
      switch (src[i]) {
        case r'\':
          buf.write(r'\');
        case "'":
          buf.write("'");
        case '"':
          buf.write('"');
        case 'n':
          buf.write('\n');
        case 't':
          buf.write('\t');
        case 'r':
          buf.write('\r');
        default:
          throw TemplateError('不支持的转义 \\${src[i]}', offset: i);
      }
    } else {
      buf.write(src[i]);
    }
    i++;
  }
  if (i >= src.length) {
    throw TemplateError('未终止的字符串', offset: start);
  }
  toks.add(Tok(TokType.strLit, start, buf.toString()));
  return i + 1;
}

int _lexNumber(String src, int start, List<Tok> toks) {
  var j = start;
  while (j < src.length && RegExp(r'[0-9]').hasMatch(src[j])) {
    j++;
  }
  final isFloat = j < src.length &&
      src[j] == '.' &&
      j + 1 < src.length &&
      RegExp(r'[0-9]').hasMatch(src[j + 1]);
  if (isFloat) {
    j++;
    while (j < src.length && RegExp(r'[0-9]').hasMatch(src[j])) {
      j++;
    }
    toks.add(Tok(TokType.floatLit, start, null,
        double.parse(src.substring(start, j))));
    return j;
  }
  final text = src.substring(start, j);
  final v = int.tryParse(text);
  if (v == null) {
    throw TemplateError('整数溢出: $text', offset: start);
  }
  toks.add(Tok(TokType.intLit, start, null, v));
  return j;
}
