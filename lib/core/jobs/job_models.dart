// 批量任务模型（02 §6）：状态/进度/输入/结果/汇总。

import 'dart:typed_data';

import '../pipeline/render_context.dart' show ImageBytesResolver;
import '../template/expressions.dart' show LogoAsset;

enum JobState { idle, running, completed, cancelled, failed }

enum JobPhase { rendering, encoding, writing }

class JobProgress {
  const JobProgress({
    required this.current,
    required this.total,
    required this.name,
    required this.phase,
  });

  final int current;
  final int total;
  final String name;
  final JobPhase phase;

  double get fraction => total == 0 ? 0 : current / total;

  String get phaseLabel => switch (phase) {
        JobPhase.rendering => '渲染中',
        JobPhase.encoding => '编码中',
        JobPhase.writing => '写出中',
      };
}

class PhotoInput {
  const PhotoInput({
    required this.bytes,
    required this.displayName,
    this.exif,
    this.logos = const [],
    this.imageResolver,
    this.filePath,
  });

  final Uint8List bytes;
  final String displayName;
  final Map<String, String>? exif;
  final List<LogoAsset> logos;
  final ImageBytesResolver? imageResolver;
  final String? filePath;
}

class PhotoResult {
  const PhotoResult.success({
    required this.name,
    required this.path,
    required this.bytesWritten,
  })  : succeeded = true,
        reason = null;

  const PhotoResult.failure({required this.name, required this.reason})
      : succeeded = false,
        path = null,
        bytesWritten = 0;

  final String name;
  final bool succeeded;
  final String? path;
  final int bytesWritten;
  final String? reason;
}

class JobSummary {
  const JobSummary({
    required this.state,
    required this.results,
    required this.elapsed,
  });

  final JobState state;
  final List<PhotoResult> results;
  final Duration elapsed;

  int get succeeded =>
      results.where((r) => r.succeeded).length;
  int get failed => results.length - succeeded;
}
