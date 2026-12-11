// Golden 基线（W3 出口的一部分；B1 先立机制）。
// 生成基线：fvm flutter test --update-goldens test/core/pipeline/golden_test.dart
// 非文字 Golden 跨平台稳定（R7：文字 Golden 分平台基线随 B2 引入）。
// 对照原版像素（scripts/compare_with_original.py + SSIM ≥ 0.9）属 B2 全量对照。

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/processors/generators.dart';
import 'package:lensmark/core/pipeline/processors/geometry.dart';
import 'package:lensmark/core/pipeline/processors/shape.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

Future<ui.Image> run1(
  Processor p,
  Map<String, Object?> fields,
  List<ui.Image> buffer,
) async {
  final ctx = RenderContext(
    exif: const {},
    imageResolver: (_) async => null,
    fonts: FontRepository(),
  );
  return (await p.process(ctx, ProcessorNode(fields), buffer)).single;
}

void main() {
  testWidgets('golden: solid_color', (tester) async {
    final img = await run1(const SolidColorProcessor(),
        {'width': 120, 'height': 80, 'color': '#2456AA'}, []);
    await expectLater(img, matchesGoldenFile('goldens/solid_color.png'));
  });

  testWidgets('golden: gradient_color（diagonal + ease_in_out）', (tester) async {
    final img = await run1(
      const GradientColorProcessor(),
      {
        'width': 120,
        'height': 80,
        'start_color': '#0F172A',
        'end_color': '#F59E0B',
        'direction': 'diagonal',
        'interpolate_method': 'ease_in_out',
      },
      [],
    );
    await expectLater(img, matchesGoldenFile('goldens/gradient_diagonal.png'));
  });

  testWidgets('golden: rounded_corner + shadow 组合', (tester) async {
    final base = await renderToImage(100, 60, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 100, 60),
          ui.Paint()..color = const ui.Color(0xFF2F6FED));
    });
    final rounded = await run1(
        const RoundedCornerProcessor(), {'border_radius': 16}, [base]);
    final shadowed = await run1(
        const ShadowProcessor(), {'shadow_radius': 24}, [rounded]);
    await expectLater(
        shadowed, matchesGoldenFile('goldens/rounded_shadow.png'));
  });

  testWidgets('golden: margin_with_ratio（3:2 → 白边补齐）', (tester) async {
    final base = await renderToImage(100, 100, (canvas) {
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 100, 100),
          ui.Paint()..color = const ui.Color(0xFF10B981));
    });
    final out = await run1(
        const MarginWithRatioProcessor(), {'ratio': '3:2'}, [base]);
    await expectLater(out, matchesGoldenFile('goldens/margin_ratio.png'));
  });

  testWidgets('golden: blur（角块模糊）', (tester) async {
    final base = await renderToImage(120, 80, (canvas) {
      canvas
        ..drawRect(const ui.Rect.fromLTWH(0, 0, 120, 80),
            ui.Paint()..color = const ui.Color(0xFFFFFFFF))
        ..drawRect(const ui.Rect.fromLTWH(10, 10, 50, 40),
            ui.Paint()..color = const ui.Color(0xFFEF4444));
    });
    final out =
        await run1(const BlurProcessor(), {'blur_radius': 8}, [base]);
    await expectLater(out, matchesGoldenFile('goldens/blur.png'));
  });
}
