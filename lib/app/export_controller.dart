// 导出控制器：UI 意图 → RenderEngine/BatchJob/OutputSink 编排。
// SharedRender：应用级共享渲染资源（预览与导出共用——C3 WYSIWYG），
// 惰性初始化（字体装载触发系统字体通知，不在应用启动路径上）。

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';

import '../core/encode/encode_settings.dart';
import '../core/exif/exif_reader.dart';
import '../core/fonts/font_repository.dart';
import '../core/jobs/batch_job.dart';
import '../core/jobs/job_models.dart';
import '../core/pipeline/pipeline_executor.dart';
import '../core/pipeline/processor.dart';
import '../core/pipeline/processors.dart';
import '../core/render/render_engine.dart';
import '../core/storage/output_sink.dart';
import 'export_state.dart';
import 'state.dart';

/// 共享渲染资源（单例语义；首次访问初始化）。
class SharedRender {
  SharedRender._();
  static final SharedRender instance = SharedRender._();

  late final RenderEngine engine;
  late final FontRepository fonts;
  bool _ready = false;
  final Completer<void> _readyCompleter = Completer<void>();

  Future<void> ensureReady() async {
    if (_ready) return;
    if (!_readyCompleter.isCompleted) {
      final fonts = FontRepository();
      for (final spec in FontRepository.builtIn) {
        try {
          debugPrint('ensureReady|load ${spec.assetPath}');
          final data = await rootBundle.load(spec.assetPath);
          await fonts.load(spec.family,
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
          debugPrint('ensureReady|loaded ${spec.family}');
        } catch (e) {
          // 字体缺失不阻塞（回退字体兜底）
          debugPrint('ensureReady|字体加载失败 ${spec.family}: $e');
        }
      }
      debugPrint('ensureReady|构造 engine');
      engine = DefaultRenderEngine(
        executor: PipelineExecutor(ProcessorRegistry(allProcessors)),
        exifReader: const ExifReader(),
      );
      this.fonts = fonts;
      _ready = true;
      _readyCompleter.complete();
    }
    return _readyCompleter.future;
  }
}

/// 默认输出目录（未设置时）：系统临时目录下 LensMark/（后续换 path_provider
/// 应用文档目录）。
String defaultOutputDir() =>
    '${Directory.systemTemp.path}${Platform.pathSeparator}LensMark';

/// 组装并执行导出（导出对话框「开始」调用）。
Future<JobSummary> runExport(WidgetRef ref,
    {required String templateJson}) async {
  final photos = ref.read(photoLibraryProvider);
  final exportState = ref.read(exportSettingsProvider);
  final runNotifier = ref.read(exportRunProvider.notifier)..reset();
  await SharedRender.instance.ensureReady();

  final dirPath = exportState.outputDir ?? defaultOutputDir();
  final sink = DirectoryOutputSink(
    Directory(dirPath),
    strategy: exportState.strategy,
    extension: exportState.settings.format.fileExt,
  );

  final job = BatchJob(
    engine: SharedRender.instance.engine,
    sink: sink,
    fonts: SharedRender.instance.fonts,
    settings: exportState.settings,
  );
  ref.read(activeJobProvider.notifier).set(job);

  final stopwatch = Stopwatch()..start();
  var lastMark = 0;
  void mark(String label) {
    final now = stopwatch.elapsedMilliseconds;
    debugPrint('export|$label|+${now - lastMark}ms|total=${now}ms');
    lastMark = now;
  }

  mark('start (${photos.length} photos, maxEdge=${exportState.settings.maxEdge})');
  final summary = await job.run(
    [
      for (final p in photos)
        PhotoInput(
          bytes: p.bytes,
          displayName: p.displayName,
          filePath: p.filePath,
        ),
    ],
    templateJson,
    onProgress: (progress) {
      mark('photo ${progress.current}/${progress.total} ${progress.phaseLabel}');
      runNotifier.setProgress(progress);
    },
  );
  mark('done: ${summary.succeeded} ok / ${summary.failed} failed');
  runNotifier.setSummary(summary);

  // 移动端：产物插入系统相册（MediaStore；无此步相册不可见）
  final saved = await _saveResultsToGallery(summary);
  if (saved >= 0) {
    runNotifier.setGallerySaved(saved);
    mark('gallery: $saved saved');
  }
  return summary;
}

/// 产物保存到系统相册。仅 Android/iOS；桌面返回 -1（导出目录自身可见）。
/// 保存到「LensMark」相册（不存在则创建）；单张失败不阻断其余。
Future<int> _saveResultsToGallery(JobSummary summary) async {
  if (!Platform.isAndroid && !Platform.isIOS) return -1;
  var saved = 0;
  for (final r in summary.results) {
    if (!r.succeeded) continue;
    try {
      await Gal.putImage(r.path!, album: 'LensMark');
      saved++;
    } on GalException catch (e) {
      debugPrint('gallery|${r.name}|${e.type.name}');
    }
  }
  return saved;
}

/// 当前运行中的任务（状态栏取消按钮用）。
class ActiveJobNotifier extends Notifier<BatchJob?> {
  @override
  BatchJob? build() => null;

  void set(BatchJob? job) => state = job;
}

final activeJobProvider =
    NotifierProvider<ActiveJobNotifier, BatchJob?>(ActiveJobNotifier.new);
