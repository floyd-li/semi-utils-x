// S3 · HEIC host 行为记录（Windows：能力取决于系统 HEVC 编解码器）
// 运行（cwd = spike/flutter_heic/）：fvm flutter test test/heic_host_test.dart
// 实测（2026-12-10，Win11 26H2 + 系统 HEVC）：host 引擎可解 HEIC（IMG_5195 → 2566×3313）
// 语义：Windows 端 HEIC 支持 =「尽力解码、失败优雅降级」，而非「必然不支持」（A2 修正）
// 本测试为行为记录型：输出实际结果，不设固定期望（不同机器可能成功或抛异常）

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const files = [
  'heic_assets/IMG_5195.HEIC',
  'heic_assets/HMD_Nokia_8.3_5G.heif',
];

final pngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
  0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
  0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Future<(int, int)> decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return (frame.image.width, frame.image.height);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PNG 对照：host 解码器可用', () async {
    final size = await decode(pngBytes);
    expect(size, (1, 1));
  });

  for (final f in files) {
    test('HEIC host 行为记录: $f', () async {
      final data = await rootBundle.load(f);
      final bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      try {
        final size = await decode(bytes);
        // ignore: avoid_print
        print('S3-host|$f|OK|${size.$1}x${size.$2}（系统 HEVC 可用）');
      } catch (e) {
        // ignore: avoid_print
        print('S3-host|$f|FAIL|$e（系统无 HEVC → UI 应提示转 JPEG）');
      }
    });
  }
}
