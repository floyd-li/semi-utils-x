// W5 冒烟测试（主入口）：与 test/app/shell_test.dart 互补，验证 main 装配。

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/storage/template_library.dart';
import 'package:lensmark/main.dart';

void main() {
  testWidgets('main 装配冒烟（1280 宽桌面布局）', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith((ref) async => const [
              TemplateEntry(id: 'standard1', name: '标准水印', json: '[]'),
            ]),
      ],
      child: const LensMarkApp(),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('LensMark'), findsOneWidget);
    expect(find.text('模板'), findsOneWidget);
    expect(find.text('输出'), findsOneWidget);
  });
}
