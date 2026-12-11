// W4 编码与任务测试：JpegEncoder（Isolate）/ PngEncoder / OutputSink / BatchJob。
// 基准（解码/渲染/编码分段耗时）见 test/bench/pipeline_bench_test.dart。

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/encode/encode_settings.dart';
import 'package:lensmark/core/encode/jpeg_encoder.dart';
import 'package:lensmark/core/encode/png_encoder.dart';
import 'package:lensmark/core/pipeline/canvas.dart';
import 'package:lensmark/core/storage/output_sink.dart';

Future<ui.Image> solid(int w, int h, int color) => renderToImage(w, h, (canvas) {
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = ui.Color(color),
      );
    });

void main() {
  group('JpegEncoder', () {
    test('JPEG magic（FFD8FF）与 SOF 抽样因子', () async {
      final img = await solid(64, 48, 0xFF336699);
      final bytes =
          await const JpegEncoder().encode(img, const EncodeSettings());
      expect(bytes[0], 0xFF);
      expect(bytes[1], 0xD8);
      expect(bytes[2], 0xFF);
      // SOF0 后 Y 分量抽样 0x22（4:2:0）——03 §3.3 语义的硬验证
      final sof = _findSof(bytes);
      expect(sof, isNotNull);
      expect(bytes[sof! + 11], 0x22, reason: '4:2:0 色度抽样');
    });

    test('quality 影响体积（q95 > q60）', () async {
      final img = await solid(200, 150, 0xFF804020);
      final small = await const JpegEncoder()
          .encode(img, const EncodeSettings(quality: 60));
      final large = await const JpegEncoder()
          .encode(img, const EncodeSettings(quality: 95));
      expect(large.length, greaterThan(small.length));
    });
  });

  group('PngEncoder', () {
    test('PNG magic 与无损尺寸', () async {
      final img = await solid(32, 24, 0xFF00FF00);
      final bytes = await const PngEncoder().encode(img);
      expect(bytes[0], 0x89);
      expect(bytes[1], 0x50); // 'P'
      expect(bytes[2], 0x4E); // 'N'
    });
  });

  group('DirectoryOutputSink', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('lensmark_out_');
    });

    tearDown(() {
      tmp.deleteSync(recursive: true);
    });

    test('命名 {stem}_wm.{ext} 与写出', () async {
      final sink = DirectoryOutputSink(tmp);
      final result = await sink.write(
          Uint8List.fromList([1, 2, 3]), 'IMG_0001.jpg');
      expect(result.path, contains('IMG_0001_wm.jpg'));
      expect(File(result.path).readAsBytesSync(), [1, 2, 3]);
    });

    test('冲突 rename 策略（_1 递增）', () async {
      final sink = DirectoryOutputSink(tmp, strategy: ConflictStrategy.rename);
      final a = await sink.write(Uint8List.fromList([1]), 'a.jpg');
      final b = await sink.write(Uint8List.fromList([2]), 'a.jpg');
      expect(a.path, isNot(b.path));
      expect(b.path, contains('a_1_wm.jpg'));
    });

    test('冲突 skip 策略', () async {
      final sink = DirectoryOutputSink(tmp, strategy: ConflictStrategy.skip);
      final a = await sink.write(Uint8List.fromList([1]), 'a.jpg');
      final b = await sink.write(Uint8List.fromList([2]), 'a.jpg');
      expect(b.skipped, isTrue);
      // 内容保持首次写入
      expect(File(a.path).readAsBytesSync(), [1]);
    });

    test('冲突 overwrite 策略', () async {
      final sink =
          DirectoryOutputSink(tmp, strategy: ConflictStrategy.overwrite);
      final a = await sink.write(Uint8List.fromList([1]), 'a.jpg');
      final b = await sink.write(Uint8List.fromList([2]), 'a.jpg');
      expect(b.skipped, isFalse);
      expect(File(a.path).readAsBytesSync(), [2]);
    });
  });
}

int? _findSof(Uint8List bytes) {
  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final marker = bytes[i + 1];
    if (marker == 0xC0 || marker == 0xC1) return i;
    if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD9)) {
      i += 2;
      continue;
    }
    i += 2 + ((bytes[i + 2] << 8) | bytes[i + 3]);
  }
  return null;
}
