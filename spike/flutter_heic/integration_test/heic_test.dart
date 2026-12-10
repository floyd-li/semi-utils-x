// S3 · HEIC 解码验证（设备端：Android API 37 / OPPO PKT110）
// 运行（cwd = spike/flutter_heic/）：
//   fvm flutter test -d 3B157Q0009200000 integration_test/heic_test.dart
// 判定（A2）：instantiateImageCodec 走平台解码器（Android ImageDecoder），
// HEIC 文件应成功解码出帧；PNG 对照排除解码器整体故障的假阴性。

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const files = [
  'heic_assets/IMG_5195.HEIC', // iPhone 拍摄
  'heic_assets/iphone_13_pro_max.HEIC', // iPhone 13 Pro Max
  'heic_assets/HMD_Nokia_8.3_5G.heif', // Android 手机拍摄
  'heic_assets/samplefilehub.heif', // 合成样张
];

// 1x1 红色 PNG（解码器对照，排除整体故障）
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
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PNG 对照：解码器可用', (tester) async {
    final size = await decode(pngBytes);
    expect(size, (1, 1));
    // ignore: avoid_print
    print('S3|png_control|OK|${size.$1}x${size.$2}');
  });

  for (final f in files) {
    testWidgets('HEIC 解码: $f', (tester) async {
      final data = await rootBundle.load(f);
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      final size = await decode(bytes); // 失败则抛异常 = 测试失败
      expect(size.$1, greaterThan(0));
      expect(size.$2, greaterThan(0));
      // ignore: avoid_print
      print('S3|$f|OK|${size.$1}x${size.$2}');
    });
  }
}
