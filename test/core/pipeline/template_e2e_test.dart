// W3 出口：7 模板端到端渲染（求值 → 编解码 → 流水线）。
// 对照：spike/fixtures/output/rt_*.jpg（S5 回灌时原版 Python 的真实输出尺寸）。
// 字体：Roboto（upstream，Apache-2.0）；中文 fallback 留 Noto Sans SC 正式引入。

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/exif/image_size.dart';
import 'package:lensmark/core/fonts/font_repository.dart';
import 'package:lensmark/core/pipeline/pipeline_executor.dart';
import 'package:lensmark/core/pipeline/processor.dart';
import 'package:lensmark/core/pipeline/processors.dart';
import 'package:lensmark/core/pipeline/render_context.dart';
import 'package:lensmark/core/template/expressions.dart';
import 'package:lensmark/core/template/json_codec.dart';
import 'package:yaml/yaml.dart';

void main() {
  final fonts = FontRepository();
  const codec = TemplateJsonCodec();

  // nikon_full 夹具（与 fixtures/expressions.yaml 一致）
  final yamlText =
      File('fixtures/expressions.yaml').readAsStringSync();
  final contextsYaml = (loadYaml(yamlText) as YamlMap)['contexts'] as YamlMap;
  final nikonYaml = contextsYaml['nikon_full'] as YamlMap;
  final ctxMap = <String, Object?>{
    for (final e in nikonYaml.entries) e.key as String: _convert(e.value),
  };
  final exif = (ctxMap['exif'] as Map).cast<String, String>();

  setUpAll(() async {
    await fonts.load('Roboto',
        File('spike/upstream/config/fonts/Roboto-Regular.ttf').readAsBytesSync());
    await fonts.load('Roboto Bold',
        File('spike/upstream/config/fonts/Roboto-Bold.ttf').readAsBytesSync());
    final notoRegular = File('assets/fonts/NotoSansSC-Regular.otf');
    if (notoRegular.existsSync()) {
      await fonts.load('Noto Sans SC', notoRegular.readAsBytesSync());
      await fonts.load(
          'Noto Sans SC Bold',
          File('assets/fonts/NotoSansSC-Bold.otf').readAsBytesSync());
    }
  });

  // 原版输出（S5 回灌产物）作为尺寸参照；缺失则用硬编码基线
  final originalOutputs = <String, (int, int)>{};
  for (final f in Directory('spike/fixtures/output').listSync()) {
    if (f is File && f.path.endsWith('.jpg')) {
      final bytes = f.readAsBytesSync();
      final size = readJpegSofSize(bytes);
      if (size != null) {
        final name = f.uri.pathSegments.last;
        originalOutputs[name] = (size.width, size.height);
      }
    }
  }

  Future<Uint8List?> resolver(String path) async {
    // auto_logo 产物（绝对路径）与 file_path（模板 image 处理器）
    final f = File(path);
    if (f.existsSync()) return f.readAsBytesSync();
    return null;
  }

  Future<ui.Image> runTemplate(String jsonText) async {
    final env = ExpressionEnv(vars: ctxMap, logos: const []);
    final evaluated = renderTemplate(jsonText, env);
    final template = codec.decode(evaluated);
    final executor = PipelineExecutor(ProcessorRegistry(allProcessors));
    final input = await decodeImage(
        File('spike/fixtures/input/roundtrip_src.jpg').readAsBytesSync());
    return executor.run(
      template,
      RenderRequest(
        exif: exif,
        imageResolver: resolver,
        fonts: fonts,
      ),
      inputImage: input,
    );
  }

  final expectations = <String, (int, int)>{
    'logo居中': (1232, 896),
    '右下角参数': (1200, 800),
    '尼康专用背景模糊': (1620, 1080),
    '文件夹名+右下角参数': (1200, 800),
    '标准水印2': (1800, 1460),
    '标准水印': (1200, 896),
    '背景模糊': (1620, 1080),
  };

  final hasInput = File('spike/fixtures/input/roundtrip_src.jpg').existsSync();

  test('输入与参照就绪说明', () {
    // ignore: avoid_print
    print(hasInput
        ? '端到端执行（原版输出参照 ${originalOutputs.length} 个）'
        : '跳过：样片不在库中（spike/python/s5_roundtrip.py 生成）');
  });

  if (!hasInput) return;

  final dump = Platform.environment['LENSMARK_DUMP'] == '1';
  final dumpDir = Directory('spike/fixtures/output/ours');
  if (dump) dumpDir.createSync(recursive: true);

  for (final entry in expectations.entries) {
    final name = entry.key;
    final expected = originalOutputs['rt_$name.jpg'] ?? entry.value;
    test('端到端：$name → ${expected.$1}x${expected.$2}', () async {
      final jsonText =
          File('fixtures/templates/$name.json').readAsStringSync();
      final img = await runTemplate(jsonText);
      expect(img.width, expected.$1,
          reason: '宽不符（原版 ${expected.$1}， ours ${img.width}）');
      expect(img.height, expected.$2,
          reason: '高不符（原版 ${expected.$2}， ours ${img.height}）');
      if (dump) {
        final data =
            await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        final bytes = data!
            .buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        File('${dumpDir.path}/$name.raw').writeAsBytesSync(bytes);
        // ignore: avoid_print
        print('dump: ${dumpDir.path}/$name.raw (${img.width}x${img.height})');
      }
    });
  }

  if (dump) {
    test('dump meta（宽高清单）', () {
      final meta = <String, Map<String, int>>{
        for (final entry in expectations.entries)
          entry.key: {
            'width': originalOutputs['rt_${entry.key}.jpg']?.$1 ??
                entry.value.$1,
            'height': originalOutputs['rt_${entry.key}.jpg']?.$2 ??
                entry.value.$2,
          },
      };
      File('${dumpDir.path}/meta.json').writeAsStringSync(
          const JsonEncoder().convert(meta));
    });
  }
}

/// YamlMap → 普通 Dart 值（递归）。
Object? _convert(Object? v) {
  if (v is YamlMap) {
    return <String, Object?>{
      for (final e in v.entries) e.key as String: _convert(e.value),
    };
  }
  if (v is YamlList) {
    return [for (final item in v) _convert(item)];
  }
  return v;
}
