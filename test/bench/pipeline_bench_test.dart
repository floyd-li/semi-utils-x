// 分段耗时基准（02 §10：解码 / 渲染 / 编码 JSON 报告；06 §3 W4 出口）。
// 运行：LENSMARK_BENCH=1 fvm flutter test test/bench/pipeline_bench_test.dart
// 报告：spike/fixtures/output/bench_report.json

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/encode/encode_settings.dart';
import 'package:lensmark/core/encode/jpeg_encoder.dart';
import 'package:lensmark/core/exif/exif_reader.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/pipeline_executor.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/processors.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/expressions.dart';
import 'package:lensmark/core/template/json_codec.dart';

void main() {
  final input = File('spike/fixtures/input/roundtrip_src.jpg');
  final templateFile = File('fixtures/templates/标准水印.json');
  if (!input.existsSync() || !templateFile.existsSync()) {
    test('跳过（样片/模板不在库中）', () {});
    return;
  }

  test('分段耗时基准（3 轮取中位）', () async {
    final fonts = FontRepository();
    await fonts.load('Roboto',
        File('spike/upstream/config/fonts/Roboto-Regular.ttf').readAsBytesSync());
    await fonts.load(
        'Roboto Bold',
        File('spike/upstream/config/fonts/Roboto-Bold.ttf')
            .readAsBytesSync());

    final bytes = input.readAsBytesSync();
    const exifReader = ExifReader();
    const encoder = JpegEncoder();
    const settings = EncodeSettings(quality: 90);

    final executor =
        PipelineExecutor(ProcessorRegistry(allProcessors));
    final decodeMs = <double>[];
    final renderMs = <double>[];
    final encodeMs = <double>[];

    for (var round = 0; round < 3; round++) {
      // ① 解码
      final sw = Stopwatch()..start();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 4000, // 预算口径：12MP 级
      );
      final source = (await codec.getNextFrame()).image;
      decodeMs.add(sw.elapsedMicroseconds / 1000.0);

      // ② 渲染（求值 + 流水线）
      final exif = await exifReader.readJpeg(bytes);
      final env = ExpressionEnv(
        vars: {
          'exif': exif,
          'file_path': input.path.replaceAll(r'\', '/'),
          'file_dir': '',
          'filename': 'roundtrip_src',
        },
        logos: const [],
      );
      final evaluated = renderTemplate(
          templateFile.readAsStringSync(), env);
      final template = const TemplateJsonCodec().decode(evaluated);
      sw.reset();
      final rendered = await executor.run(
        template,
        RenderRequest(
          exif: exif,
          imageResolver: (_) async => null,
          fonts: fonts,
        ),
        inputImage: source,
      );
      renderMs.add(sw.elapsedMicroseconds / 1000.0);

      // ③ 编码（Isolate）
      sw.reset();
      final jpeg = await encoder.encode(rendered, settings);
      encodeMs.add(sw.elapsedMicroseconds / 1000.0);

      if (round == 2) {
        // ignore: avoid_print
        print('bench|jpeg_bytes=${jpeg.length}');
        rendered.dispose();
      }
    }

    double median(List<double> v) {
      final s = [...v]..sort();
      return s[s.length ~/ 2];
    }

    final report = {
      'device': 'windows-desktop (i5-12400)',
      'input': '1200x800 → targetWidth 4000 (12MP 口径)',
      'template': '标准水印',
      'settings': {'quality': 90, 'chroma': '4:2:0'},
      'decode_median_ms': double.parse(median(decodeMs).toStringAsFixed(1)),
      'render_median_ms': double.parse(median(renderMs).toStringAsFixed(1)),
      'encode_median_ms': double.parse(median(encodeMs).toStringAsFixed(1)),
      'total_median_ms': double.parse(
          (median(decodeMs) + median(renderMs) + median(encodeMs))
              .toStringAsFixed(1)),
      'budget_desktop_ms': 3000,
      'rounds': {'decode': decodeMs, 'render': renderMs, 'encode': encodeMs},
    };
    // ignore: avoid_print
    print('BENCH|${const JsonEncoder().convert(report)}');
    File('spike/fixtures/output/bench_report.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  });
}
