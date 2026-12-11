// BatchJob：批量任务（Init/Step/Poll/Cancel——02 §6）。
// 语义：逐张「渲染 → 编码 → 写出」；渲染串行（dart:ui 仅根 isolate）、
// 编码走 Isolate 不阻塞 UI；协作式取消（进行中的一张完成后停止，
// 即「取消 ≤ 1 张内停止」）；单张失败不中断批次（结果汇总含原因）。

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../encode/encode_settings.dart';
import '../encode/jpeg_encoder.dart';
import '../encode/png_encoder.dart';
import '../errors.dart';
import '../fonts/font_repository.dart';
import '../render/render_engine.dart';
import '../storage/output_sink.dart';
import '../template/expressions.dart' show LogoAsset;
import 'job_models.dart';

class BatchJob {
  BatchJob({
    required this.engine,
    required this.sink,
    required this.fonts,
    this.logos = const [],
    this.settings = const EncodeSettings(),
    this.concurrency = 1,
  });

  final RenderEngine engine;
  final OutputSink sink;
  final FontRepository fonts;

  /// Logo 清单（auto_logo 用；批级注入）。
  final List<LogoAsset> logos;
  final EncodeSettings settings;

  /// 编码并发（渲染串行，编码 Isolate 池；v1 默认 1——02 §3.3）。
  final int concurrency;

  var _cancelled = false;
  var _state = JobState.idle;

  JobState get state => _state;

  /// 执行批次；进度经 [onProgress] 推送（Poll），返回结果汇总。
  Future<JobSummary> run(
    List<PhotoInput> photos,
    String templateJson, {
    void Function(JobProgress)? onProgress,
  }) async {
    if (_state == JobState.running) {
      throw StateError('任务已在运行');
    }
    _state = JobState.running;
    _cancelled = false;

    final results = <PhotoResult>[];
    final started = DateTime.now();

    for (var i = 0; i < photos.length; i++) {
      if (_cancelled) break; // 协作取消：未开始的张不再处理
      final photo = photos[i];
      onProgress?.call(JobProgress(
        current: i + 1,
        total: photos.length,
        name: photo.displayName,
        phase: JobPhase.rendering,
      ));

      try {
        final image = await engine.render(RenderInput(
          bytes: photo.bytes,
          templateJson: templateJson,
          fonts: fonts,
          exif: photo.exif,
          logos: logos,
          imageResolver: photo.imageResolver,
          filePath: photo.filePath,
          maxEdge: settings.maxEdge,
        ));
        onProgress?.call(JobProgress(
          current: i + 1,
          total: photos.length,
          name: photo.displayName,
          phase: JobPhase.encoding,
        ));
        final bytes = await _encode(image);
        image.dispose();
        final written = await sink.write(bytes, photo.displayName);
        results.add(PhotoResult.success(
          name: photo.displayName,
          path: written.path,
          bytesWritten: bytes.length,
        ));
      } on TemplateError catch (e) {
        results.add(PhotoResult.failure(
            name: photo.displayName, reason: '模板: $e'));
      } on ExifError catch (e) {
        results.add(PhotoResult.failure(
            name: photo.displayName, reason: 'EXIF: $e'));
      } on OutputError catch (e) {
        results.add(PhotoResult.failure(
            name: photo.displayName, reason: '输出: $e'));
      } catch (e) {
        // 失败继续：单张失败不中断批次（02 §6）
        results.add(
            PhotoResult.failure(name: photo.displayName, reason: '$e'));
      }
    }

    _state = _cancelled ? JobState.cancelled : JobState.completed;
    return JobSummary(
      state: _state,
      results: results,
      elapsed: DateTime.now().difference(started),
    );
  }

  Future<Uint8List> _encode(ui.Image image) =>
      switch (settings.format) {
        OutputFormat.jpeg =>
          const JpegEncoder().encode(image, settings),
        OutputFormat.png => const PngEncoder().encode(image),
      };

  /// 请求取消（进行中的一张完成后停止——出口标准「取消 ≤ 1 张内停止」）。
  void cancel() {
    if (_state == JobState.running) _cancelled = true;
  }
}
