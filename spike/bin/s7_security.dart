// S7 · 安全面验证：求值器攻击 + 值注入语义 + 模板导入校验 + 静态 no-eval
// 通过标准（06 §2）：全部被拒绝/降级
// 运行（cwd = spike/）：fvm dart run bin/s7_security.dart
// 副作用：把测试向量导出到 fixtures/security/（供 W1 Validator 单测复用）

import 'dart:convert';
import 'dart:io';

import 'package:spike/src/s5_evaluator.dart';
import 'package:spike/src/s7_validator.dart';

void main() {
  var pass = 0;
  var fail = 0;

  void check(String name, bool ok, [String detail = '']) {
    if (ok) {
      pass++;
      print('PASS  $name');
    } else {
      fail++;
      print('FAIL  $name${detail.isEmpty ? '' : ' :: $detail'}');
    }
  }

  final env = Env(
    vars: {
      'exif': {
        'Make': 'NIKON CORPORATION',
        'ImageWidth': '1200',
        'ImageHeight': '800',
      },
      'file_path': 'D:/x/y.jpg',
      'file_dir': 'D:/x',
      'filename': 'y',
    },
    logosDirPath: 'upstream/config/logos',
  );

  // ── ① 表达式攻击：求值器必须拒绝（TemplateError）或降级（无信息输出） ──
  // expect: 'error' → TemplateError；'empty' → 渲染为 ''
  final exprCases = <(String, String, String)>[
    ('a1 经典 Jinja 逃逸', "{{ ''.__class__.__mro__[1].__subclasses__() }}", 'error'),
    ('a2 attr 过滤器', "{{ ''|attr('__class__') }}", 'error'),
    ('a3 open 函数', "{{ open('x') }}", 'error'),
    ('a4 range 函数', '{{ range(10) }}', 'error'),
    ('a5 safe 过滤器', "{{ exif.Make|safe }}", 'error'),
    ('a6 方括号字符串索引（文法外）', "{{ exif['Make'] }}", 'error'),
    ('a7 超长表达式 >1024', '{{${'x' * 1100}}}}', 'error'),
    ('a8 深嵌套 >32', '{{${'[' * 40}${']' * 40}}}}', 'error'),
    ('a9 Jinja 语句块', '{% for x in y %}{{x}}{% endfor %}', 'error'),
    ('a10 整数字面量溢出', '{{ ${'9' * 30} }}', 'error'),
    ('a11 属性探测降级（无泄露）', "{{ exif.__class__ }}", 'empty'),
    ('a12 未定义变量降级', '{{ config }}', 'empty'),
  ];

  for (final (name, src, expect) in exprCases) {
    try {
      final out = renderTemplate(src, env);
      check(name, expect == 'empty' && out == '',
          '期望 $expect，实际渲染 "${out.length > 60 ? out.substring(0, 60) : out}"');
    } on TemplateError catch (e) {
      check(name, expect == 'error', '期望 $expect，实际 TemplateError: $e');
    }
  }

  // ── ② 值注入：EXIF 值中出现的 {{ }} 不再求值（单遍语义，关键安全属性） ──
  final injEnv = Env(
    vars: {
      'exif': {
        'Make': '{{file_path}}',
        'Model': "{{ ''.__class__.__mro__ }}",
      },
      'file_path': 'D:/secret/path.jpg',
      'file_dir': 'D:/secret',
      'filename': 'path',
    },
    logosDirPath: 'upstream/config/logos',
  );
  final out1 = renderTemplate('{{exif.Make}}', injEnv);
  check('c1 值内嵌表达式不重解析', out1 == '{{file_path}}', '实际: $out1');
  final out2 = renderTemplate('{{exif.Model}}', injEnv);
  check(
      'c2 值内嵌逃逸载荷不执行',
      out2 == "{{ ''.__class__.__mro__ }}",
      '实际: $out2');

  // ── ③ 模板导入校验：恶意模板全部被拒，合法模板（含 x 扩展）通过 ──
  final validator = TemplateValidator();

  // (name, 模板 JSON 文本, 期望命中的规则前缀)
  final evilCases = <(String, String, String)>[
    ('t01 顶层非数组', '{"processor_name":"solid_color"}', 'json/top'),
    ('t02 空数组', '[]', 'json/empty'),
    (
      't04 缺 processor_name',
      '[{"width":10,"height":10}]',
      'node/processor',
    ),
    ('t05 未知 processor', '[{"processor_name":"eval"}]', 'node/processor'),
    (
      't06 Windows 绝对路径',
      '[{"processor_name":"rich_text","text":"a","font_path":"C:\\\\Windows\\\\evil.ttf"}]',
      'path/font_path',
    ),
    (
      't07 Unix 绝对路径',
      '[{"processor_name":"rich_text","text":"a","font_path":"/etc/passwd"}]',
      'path/font_path',
    ),
    (
      't08 父目录穿越',
      '[{"processor_name":"rich_text","text":"a","font_path":"../../secret.ttf"}]',
      'path/font_path',
    ),
    (
      't09 嵌套穿越',
      '[{"processor_name":"rich_text","text":"a","font_path":"fonts/../../x.ttf"}]',
      'path/font_path',
    ),
    (
      't10 盘符路径（image.path）',
      '[{"processor_name":"image","path":"D:/evil.png"}]',
      'path/path',
    ),
    (
      't12 select 非法 JSON',
      '[{"processor_name":"alignment","select":"not json"}]',
      'param/select',
    ),
    (
      't13 select 负索引',
      '[{"processor_name":"alignment","select":"[-1]"}]',
      'param/select',
    ),
    (
      't14 select 混入字符串',
      '[{"processor_name":"alignment","select":"[0,1,\\"a\\"]"}]',
      'param/select',
    ),
  ];

  for (final (name, jsonText, expectRule) in evilCases) {
    final v = validator.validateBytes(utf8.encode(jsonText));
    check(
        name,
        v.isNotEmpty && v.any((x) => x.rule.startsWith(expectRule)),
        '违规: ${v.isEmpty ? '(无)' : v.map((x) => x.toString()).join('; ')}');
  }

  // 结构性用例（体积大，内存构造）
  final manyNodes =
      '[${List.filled(51, '{"processor_name":"solid_color","width":1,"height":1}').join(',')}]';
  check(
      't03 节点数 51 > 50',
      validator
          .validateText(manyNodes)
          .any((x) => x.rule == 'nodes/count'));

  final longText =
      '[{"processor_name":"rich_text","text":"${'a' * 2001}"}]';
  check(
      't11 文本 2001 > 2000 字符',
      validator.validateText(longText).any((x) => x.rule == 'text/length'));

  final bigFile =
      '[{"processor_name":"solid_color","color":"${'a' * (1024 * 1024)}"}]';
  check(
      't15 文件 > 1MB',
      validator
          .validateBytes(utf8.encode(bigFile))
          .any((x) => x.rule == 'file/size'));

  final badUtf8 = [0x5B, 0x7B, 0xFF, 0xFE, 0x7D, 0x5D];
  check(
      't16 非 UTF-8 字节',
      validator.validateBytes(badUtf8).any((x) => x.rule == 'file/encoding'));

  // 合法对照：原版标准水印（含 {{auto_logo()}} 表达式）必须通过
  final goodSrc =
      File('upstream/config/templates/标准水印.json').readAsStringSync(encoding: utf8);
  final goodViol = validator.validateText(goodSrc);
  check('g01 原版标准水印通过（无误杀）', goodViol.isEmpty,
      '违规: ${goodViol.map((x) => x.toString()).join('; ')}');

  // 前向兼容：附加 x 扩展键后仍通过
  final goodWithX = (jsonDecode(goodSrc) as List)
      .cast<Map>()
      .map((n) => {...n, 'x': {'app': 'lensmark', 'note': 'forward-compat'}})
      .toList();
  final xViol = validator.validateText(jsonEncode(goodWithX));
  check('g02 x 扩展键不触发误杀', xViol.isEmpty,
      '违规: ${xViol.map((x) => x.toString()).join('; ')}');

  // ── ④ 静态 no-eval 检查（lib/ 为安全关键代码） ──
  final forbidden = [
    RegExp(r'\beval\s*\('),
    RegExp(r'Function\s*\.\s*apply'),
    RegExp(r'dart:mirrors'),
    RegExp(r'noSuchMethod'),
  ];
  var violations = 0;
  final libFiles = [
    ...Directory('lib').listSync(recursive: true).whereType<File>(),
  ].where((f) => f.path.endsWith('.dart')).toList();
  for (final f in libFiles) {
    final src = f.readAsStringSync(encoding: utf8);
    for (final pat in forbidden) {
      if (pat.hasMatch(src)) {
        violations++;
        print('      静态检查命中: ${f.path} ~ ${pat.pattern}');
      }
    }
  }
  check(
      's1 lib/ 无 eval / Function.apply / mirrors / noSuchMethod'
      '（${libFiles.length} 文件）',
      violations == 0);

  // ── 导出测试向量到 fixtures/security/（供 W1 复用） ──
  final secDir = Directory('fixtures/security')..createSync(recursive: true);
  for (final (name, jsonText, _) in evilCases) {
    final file = name
        .split(' ')
        .first
        .replaceAll(RegExp(r'[^0-9a-zA-Z_]'), '_');
    File('${secDir.path}/$file.json').writeAsStringSync(jsonText);
  }
  for (final (name, jsonText) in [
    ('t03_51_nodes', manyNodes),
    ('t11_long_text', longText),
  ]) {
    File('${secDir.path}/$name.json').writeAsStringSync(jsonText);
  }
  File('${secDir.path}/good_standard.json')
      .writeAsStringSync(goodSrc, encoding: utf8);
  File('${secDir.path}/good_standard_with_x.json')
      .writeAsStringSync(jsonEncode(goodWithX));

  print('----');
  print('PASS $pass / ${pass + fail}');
  print('向量已导出: fixtures/security/ (${secDir.listSync().length} 文件)');
  exit(fail == 0 ? 0 : 1);
}
