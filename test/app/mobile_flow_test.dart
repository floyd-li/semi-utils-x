// 断点函数 + MobileFlow 组件冒烟。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/app/breakpoints.dart';
import 'package:lensmark/app/mobile_flow.dart';
import 'package:lensmark/core/storage/template_library.dart';
import 'package:lensmark/main.dart';

void main() {
  test('断点：<800 移动，800–1199 紧凑桌面，≥1200 完整桌面', () {
    expect(isMobileWidth(390), isTrue);
    expect(isMobileWidth(799), isTrue);
    expect(isMobileWidth(800), isFalse);
    expect(isCompactDesktop(800), isTrue);
    expect(isCompactDesktop(1199), isTrue);
    expect(isFullDesktop(1200), isTrue);
  });

  testWidgets('MobileFlow：空态与「从相册选择」', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: MobileFlow()),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('从相册选择'), findsOneWidget);
    expect(find.text('选择要加水印的照片'), findsOneWidget);
  });

  testWidgets('MobileFlow：编辑步骤提示先选片', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith((ref) async => const []),
      ],
      child: const MaterialApp(home: MobileFlow()),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('编辑'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('先回到选片'), findsOneWidget);
  });

  testWidgets('main 装配：桌面 1280 走三栏（添加照片按钮）', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith((ref) async => const []),
      ],
      child: const LensMarkApp(),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('添加照片'), findsOneWidget);
  });

  testWidgets('main 装配：移动 390 走三步流（选片空态）', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        builtInTemplatesProvider.overrideWith((ref) async => const []),
      ],
      child: const LensMarkApp(),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('从相册选择'), findsOneWidget);
    expect(find.text('添加照片'), findsNothing);
  });
}
