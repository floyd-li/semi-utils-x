// W5 冒烟：应用壳装配 / 三栏结构 / 模板选择联动。
// 模板数据经 builtInTemplatesProvider override 注入（不依赖 rootBundle 顺序）。

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/app/state.dart';
import 'package:lensmark/core/storage/template_library.dart';
import 'package:lensmark/main.dart';

void _desktop(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

const _fakeTemplates = [
  TemplateEntry(id: 'standard1', name: '标准水印', json: '[]'),
  TemplateEntry(id: 'blur', name: '背景模糊', json: '[]'),
  TemplateEntry(id: 'center_logo', name: 'logo居中', json: '[]'),
];

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      builtInTemplatesProvider.overrideWith((ref) async => _fakeTemplates),
    ],
    child: const LensMarkApp(),
  ));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('应用启动：品牌/工具栏/状态栏可见', (tester) async {
    _desktop(tester);
    await _pumpApp(tester);

    expect(find.text('LensMark'), findsOneWidget);
    expect(find.text('添加照片'), findsOneWidget);
    expect(find.text('就绪'), findsOneWidget);
    expect(find.text('0 张 · 模板：未选择'), findsOneWidget);
  });

  testWidgets('模板 Tab 列出注入的模板', (tester) async {
    _desktop(tester);
    await _pumpApp(tester);

    expect(find.text('标准水印'), findsOneWidget);
    expect(find.text('背景模糊'), findsOneWidget);
    expect(find.text('logo居中'), findsOneWidget);
  });

  testWidgets('选择模板 → 状态栏联动', (tester) async {
    _desktop(tester);
    await _pumpApp(tester);

    await tester.tap(find.text('标准水印'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('0 张 · 模板：标准水印'), findsOneWidget);
  });

  test('主题模式状态', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(themeModeProvider), ThemeModePref.system);
    container.read(themeModeProvider.notifier).set(ThemeModePref.dark);
    expect(container.read(themeModeProvider), ThemeModePref.dark);
  });
}
