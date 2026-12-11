// RenderEngine：字节 → 最终图像的统一编排（02 §4.3）。
// 解码（maxEdge 解码级缩放，防走样）→ 模板求值 → 流水线执行。
// 预览 = 同一入口（scale < 1）；导出 scale = 1（预览=导出，C3 WYSIWYG）。

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../exif/exif_reader.dart';
import '../exif/image_size.dart';
import '../fonts/font_repository.dart';
import '../pipeline/pipeline_executor.dart';
import '../pipeline/render_context.dart';
import '../template/expressions.dart';
import '../template/json_codec.dart';

/// 渲染引擎接口（02 §2：core 对外暴露接口；BatchJob/预览共用）。
abstract interface class RenderEngine {
  Future<ui.Image> render(RenderInput input);
}

/// 默认实现：解码 → 求值 → 流水线（02 §4.3）。
class DefaultRenderEngine implements RenderEngine {
  const DefaultRenderEngine({
    required this.executor,
    required this.exifReader,
  });

  final PipelineExecutor executor;
  final ExifReader exifReader;

  /// 渲染一张照片（templateJson 为求值前的原始 JSON 文本）。
  @override
  Future<ui.Image> render(RenderInput input) async {
    final sw = Stopwatch()..start();
    debugPrint('render|start|bytes=${input.bytes.length}');
    // 1) 解码（maxEdge 解码级缩放；预览 scale 时同步缩小）
    final source = await _decode(input.bytes, input.maxEdge, input.scale);
    debugPrint('render|decoded|${source.width}x${source.height}|+${sw.elapsedMilliseconds}ms');

    // 2) EXIF（调用方注入或现场解析；ImageWidth 缺失时 ExifReader 已做
    //    SOF 兜底——vw/vh 依赖 exif['ImageWidth']）。
    //    HEIC/HEIF：纯 Dart 解析器不支持（W6 真机实测会挂死），走平台通道
    //    （platform/exif_channel.dart，未注入时用空 EXIF——模板变量走 default）
    Map<String, String> exif;
    if (input.exif != null) {
      exif = input.exif!;
    } else if (detectContainer(input.bytes) == ImageContainer.heif) {
      debugPrint('render|exif|HEIC 分流（空 EXIF）|+${sw.elapsedMilliseconds}ms');
      exif = const {};
    } else {
      exif = await exifReader
          .readJpeg(input.bytes)
          .timeout(const Duration(seconds: 15), onTimeout: () {
        throw TimeoutException('EXIF 解析超时（>15s）');
      });
    }
    debugPrint('render|exif|${exif.length} 字段|+${sw.elapsedMilliseconds}ms');

    // 3) 模板求值（F6：先全部 {{ }} 求值 → 合法 JSON）
    final env = ExpressionEnv(
      vars: {
        'exif': exif,
        'file_path': input.filePath ?? '',
        'file_dir': _dirOf(input.filePath),
        'filename': _stemOf(input.filePath),
      },
      logos: input.logos,
    );
    final evaluated = renderTemplate(input.templateJson, env);
    final template = const TemplateJsonCodec().decode(evaluated);
    debugPrint('render|template 求值完成|+${sw.elapsedMilliseconds}ms');

    // 4) 流水线
    final result = await executor.run(
      template,
      RenderRequest(
        exif: exif,
        imageResolver: input.imageResolver ?? _nullResolver,
        fonts: input.fonts,
        scale: input.scale,
        filePath: input.filePath,
      ),
      inputImage: source,
    );
    debugPrint('render|pipeline done|${result.width}x${result.height}|+${sw.elapsedMilliseconds}ms');
    return result;
  }

  Future<ui.Image> _decode(Uint8List bytes, int? maxEdge, double scale) async {
    var targetWidth = maxEdge;
    if (scale != 1.0 && targetWidth != null) {
      targetWidth = (targetWidth * scale).round();
    }
    // 解码超时（大 HEIC/慢速硬解挂死保护；W6 真机实测必要性）
    final sw = Stopwatch()..start();
    debugPrint('decode|instantiateImageCodec|targetWidth=$targetWidth|bytes=${bytes.length}');
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: targetWidth,
    ).timeout(const Duration(seconds: 30), onTimeout: () {
      debugPrint('decode|!!! instantiateImageCodec 超时 30s');
      throw TimeoutException('图像解码超时（>30s）');
    });
    debugPrint('decode|codec ready|+${sw.elapsedMilliseconds}ms');
    final frame = await codec.getNextFrame().timeout(const Duration(seconds: 30), onTimeout: () {
      debugPrint('decode|!!! getNextFrame 超时 30s');
      throw TimeoutException('帧获取超时（>30s）');
    });
    debugPrint('decode|frame ready|+${sw.elapsedMilliseconds}ms');
    return frame.image;
  }

  static Future<Uint8List?> _nullResolver(String path) async => null;
}

String _dirOf(String? filePath) {
  if (filePath == null) return '';
  final normalized = filePath.replaceAll(r'\', '/');
  final idx = normalized.lastIndexOf('/');
  return idx < 0 ? '' : normalized.substring(0, idx);
}

String _stemOf(String? filePath) {
  if (filePath == null) return '';
  final normalized = filePath.replaceAll(r'\', '/');
  final name = normalized.substring(normalized.lastIndexOf('/') + 1);
  final dot = name.lastIndexOf('.');
  return dot < 0 ? name : name.substring(0, dot);
}


/// 渲染输入（RenderEngine.render 的参数聚合）。
class RenderInput {
  const RenderInput({
    required this.bytes,
    required this.templateJson,
    required this.fonts,
    this.exif,
    this.logos = const [],
    this.imageResolver,
    this.filePath,
    this.maxEdge,
    this.scale = 1.0,
  });

  final Uint8List bytes;
  final String templateJson;
  final FontRepository fonts;
  final Map<String, String>? exif;
  final List<LogoAsset> logos;
  final ImageBytesResolver? imageResolver;
  final String? filePath;
  final int? maxEdge;
  final double scale;
}
