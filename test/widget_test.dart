// W0 冒烟测试：应用可构建、可 pump。
// W1 起各模块的表格驱动测试在 test/core/ 下展开。

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/main.dart';

void main() {
  testWidgets('应用启动冒烟', (tester) async {
    await tester.pumpWidget(const LensMarkApp());
    expect(find.text('LensMark · W0'), findsOneWidget);
  });
}
