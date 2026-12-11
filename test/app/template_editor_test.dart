// W7 部分：JSON 编辑器（校验反馈 + 保存用户模板 + 选择联动）。

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/app/widgets/template_json_editor.dart';
import 'package:lensmark/core/storage/template_library.dart';
import 'package:lensmark/core/storage/user_templates.dart';

const _templates = [
  TemplateEntry(id: 'standard1', name: '标准水印', json: '[]'),
];

void main() {
  late Directory tmpDir;

  setUp(() {
    tmpDir = Directory.systemTemp.createTempSync('lensmark_ut_');
    // 重定向用户模板目录（测试隔离）
  });

  tearDown(() {
    tmpDir.deleteSync(recursive: true);
  });

  Future<void> pumpEditor(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith(
            (ref) => Future.value(_templates)),
        userTemplatesProvider.overrideWith(
            () => _UserTemplatesForTest(tmpDir)),
      ],
      child: const MaterialApp(
        home: Scaffold(body: TemplateJsonEditor()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    // 展开编辑器
    await tester.tap(find.text('高级：编辑 JSON'));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('合法 JSON 无错误提示，非法 JSON 显示违规', (tester) async {
    await pumpEditor(tester);

    await tester.enterText(find.byType(TextField),
        '[{"processor_name":"solid_color","width":10,"height":10}]');
    await tester.pump();

    expect(find.textContaining('非法'), findsNothing);

    await tester.enterText(find.byType(TextField),
        '[{"processor_name":"eval"}]');
    await tester.pump();

    expect(find.textContaining('未注册'), findsOneWidget);
  });

  test('用户模板保存：文件写入 + 读回一致', () async {
    final container = ProviderContainer(overrides: [
      userTemplatesProvider.overrideWith(
          () => _UserTemplatesForTest(tmpDir)),
    ]);
    addTearDown(container.dispose);

    // build 触发 _load（目录空）
    expect(container.read(userTemplatesProvider), isEmpty);

    final entry = await container
        .read(userTemplatesProvider.notifier)
        .save('我的水印', '[{"processor_name":"solid_color"}]');
    final files = tmpDir.listSync().whereType<File>().toList();
    expect(files, hasLength(1));
    expect(files.single.readAsStringSync(), contains('solid_color'));
    expect(entry.name, '我的水印');
    expect(container.read(userTemplatesProvider), hasLength(1));
    expect(container.read(userTemplatesProvider).first.json,
        contains('solid_color'));
  });

  test('用户模板删除', () async {
    final container = ProviderContainer(overrides: [
      userTemplatesProvider.overrideWith(
          () => _UserTemplatesForTest(tmpDir)),
    ]);
    addTearDown(container.dispose);

    container.read(userTemplatesProvider); // build
    final entry = await container
        .read(userTemplatesProvider.notifier)
        .save('待删', '[]');
    expect(container.read(userTemplatesProvider), hasLength(1));
    await container.read(userTemplatesProvider.notifier).delete(entry.id);
    expect(container.read(userTemplatesProvider), isEmpty);
  });
}

/// 测试用用户模板 Notifier（目录隔离）。
class _UserTemplatesForTest extends UserTemplatesNotifier {
  _UserTemplatesForTest(this.dir);

  final Directory dir;

  @override
  Directory userTemplatesDir() => dir;
}

