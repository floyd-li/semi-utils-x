// blur σ 校准实验（LENSMARK_DUMP=1 触发 dump）：
// 对同一输入分别以 σ = 5×{1, 1.5, 2, 3} 模糊，Python 侧与 Pillow
// GaussianBlur(radius=5) 对比（结论：σ=radius 最优，见 daily 2026-12-11）。
// 运行：LENSMARK_DUMP=1 fvm flutter test test/core/pipeline/blur_calib_test.dart

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/processors/shape.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/model.dart';

Future<Uint8List?> _noImage(String path) async => null;

void main() {
  final input = File('spike/fixtures/input/roundtrip_src.jpg');
  if (!input.existsSync()) {
    test('跳过（输入样片不在库中）', () {});
    return;
  }

  test('blur σ 扫描 dump', () async {
    final fonts = FontRepository();
    final ctx = RenderContext(
      exif: const {},
      imageResolver: _noImage,
      fonts: fonts,
    );
    final bytes = input.readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    final img = (await codec.getNextFrame()).image;

    final dir = Directory('spike/fixtures/output/blur_calib')
      ..createSync(recursive: true);
    for (final k in [1.0, 1.5, 2.0, 3.0]) {
      final out = await const BlurProcessor().process(
        ctx,
        ProcessorNode({'processor_name': 'blur', 'blur_radius': 5 * k}),
        [img],
      );
      final data =
          await out.single.toByteData(format: ui.ImageByteFormat.rawRgba);
      File('${dir.path}/sigma_${k.toStringAsFixed(1)}.raw')
          .writeAsBytesSync(data!.buffer.asUint8List());
    }
    final inData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    File('${dir.path}/input.raw').writeAsBytesSync(inData!.buffer
        .asUint8List(inData.offsetInBytes, inData.lengthInBytes));
    // ignore: avoid_print
    print('blur 校准 dump 完成: ${dir.path}');
  });
}
