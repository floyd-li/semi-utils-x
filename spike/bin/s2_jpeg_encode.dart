// S2 · package:image JPEG 编码性能与色度抽样验证
// 口径：12MP (4000x3000) rawRgba → Image.fromBytes → JpegEncoder
// 判定：A1（桌面 ≤ 3s、4:2:0 支持）、A5（Isolate.run 中可运行）
// 运行：dart run bin/s2_jpeg_encode.dart（JIT）/ dart compile exe 后运行（AOT）

import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart';

const int w = 4000;
const int h = 3000;

/// photo 类内容：平滑渐变 + 低幅噪声（贴近真实照片的压缩难度）
Uint8List genPhoto() {
  final raw = Uint8List(w * h * 4);
  final rnd = Random(42);
  for (var y = 0; y < h; y++) {
    final g = 96 + 80 * sin(y / h * 3 * pi);
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final r = 120 + 100 * sin(x / w * 2 * pi) + (rnd.nextInt(9) - 4);
      final b = 140 + 80 * sin((x / w + y / h) * pi) + (rnd.nextInt(9) - 4);
      raw[i] = r.clamp(0, 255).toInt();
      raw[i + 1] = g.toInt().clamp(0, 255);
      raw[i + 2] = b.clamp(0, 255).toInt();
      raw[i + 3] = 255;
    }
  }
  return raw;
}

/// 纯噪声：JPEG 最坏情况（DCT 高频满载）
Uint8List genNoise() {
  final raw = Uint8List(w * h * 4);
  final rnd = Random(7);
  for (var i = 0; i < raw.length; i += 4) {
    raw[i] = rnd.nextInt(256);
    raw[i + 1] = rnd.nextInt(256);
    raw[i + 2] = rnd.nextInt(256);
    raw[i + 3] = 255;
  }
  return raw;
}

/// 解析 SOF 标记，输出各分量抽样因子（h x v），硬验证色度抽样
String samplingOf(List<int> jpeg) {
  var i = 2; // 跳过 FFD8
  while (i + 1 < jpeg.length) {
    if (jpeg[i] != 0xFF) {
      i++;
      continue;
    }
    final marker = jpeg[i + 1];
    if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD9)) {
      i += 2;
      continue;
    }
    final len = (jpeg[i + 2] << 8) | jpeg[i + 3];
    if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
      final nc = jpeg[i + 9];
      final parts = <String>[];
      for (var c = 0; c < nc; c++) {
        final hv = jpeg[i + 11 + c * 3];
        parts.add('${jpeg[i + 10 + c * 3]}=${hv >> 4}x${hv & 15}');
      }
      return 'SOF: ${parts.join(' ')}';
    }
    i += 2 + len;
  }
  return 'SOF not found';
}

Future<void> main(List<String> args) async {
  final runs = args.isNotEmpty ? (int.tryParse(args[0]) ?? 3) : 3;
  final configs = <(int, JpegChroma)>[
    (90, JpegChroma.yuv420), // 原版典型导出
    (90, JpegChroma.yuv444),
    (95, JpegChroma.yuv444),
  ];

  for (final content in ['photo', 'noise']) {
    final raw = content == 'photo' ? genPhoto() : genNoise();

    // wrap：rawRgba → Image（真实流水线必经转换，单独计时）
    final wrapTimes = <double>[];
    for (var r = 0; r < runs; r++) {
      final sw = Stopwatch()..start();
      Image.fromBytes(
          width: w, height: h, bytes: raw.buffer, numChannels: 4);
      wrapTimes.add(sw.elapsedMicroseconds / 1000.0);
    }
    wrapTimes.sort();
    print('S2|content=$content|stage=wrap_raw_to_image|'
        'median_ms=${wrapTimes[runs >> 1].toStringAsFixed(0)}');

    final img = Image.fromBytes(
        width: w, height: h, bytes: raw.buffer, numChannels: 4);

    for (final (q, chroma) in configs) {
      JpegEncoder(quality: q).encode(img, chroma: chroma); // 预热
      final times = <double>[];
      var out = Uint8List(0);
      for (var r = 0; r < runs; r++) {
        final sw = Stopwatch()..start();
        out = JpegEncoder(quality: q).encode(img, chroma: chroma);
        times.add(sw.elapsedMicroseconds / 1000.0);
      }
      times.sort();
      print('S2|content=$content|q=$q|chroma=$chroma|mode=main|'
          'times=${times.map((t) => t.toStringAsFixed(0)).join(',')}|'
          'median_ms=${times[runs >> 1].toStringAsFixed(0)}|'
          'bytes=${out.length}|${samplingOf(out)}');
    }

    // A5：Isolate.run 中编码（验证不依赖 dart:ui；闭包仅捕获可发送值）
    final isoMs = await Isolate.run(() {
      final im = Image.fromBytes(
          width: w, height: h, bytes: raw.buffer, numChannels: 4);
      final sw = Stopwatch()..start();
      JpegEncoder(quality: 90).encode(im, chroma: JpegChroma.yuv420);
      return sw.elapsedMicroseconds / 1000.0;
    });
    print('S2|content=$content|q=90|chroma=yuv420|mode=isolate|'
        'ms=${isoMs.toStringAsFixed(0)}');
  }
}
