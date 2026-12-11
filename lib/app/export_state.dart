// 导出设置与运行状态（检查器输出 Tab ↔ BatchJob）。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/encode/encode_settings.dart';
import '../core/jobs/job_models.dart';
import '../core/storage/output_sink.dart';

class ExportSettingsState {
  const ExportSettingsState({
    this.settings = const EncodeSettings(),
    this.strategy = ConflictStrategy.rename,
    this.outputDir,
  });

  final EncodeSettings settings;
  final ConflictStrategy strategy;

  /// 输出目录（null = 默认文档目录，W5 B2 用 path_provider 解析）。
  final String? outputDir;

  ExportSettingsState copyWith({
    EncodeSettings? settings,
    ConflictStrategy? strategy,
    String? outputDir,
    bool replaceDir = false,
  }) =>
      ExportSettingsState(
        settings: settings ?? this.settings,
        strategy: strategy ?? this.strategy,
        outputDir: replaceDir ? outputDir : (outputDir ?? this.outputDir),
      );
}

class ExportSettingsNotifier extends Notifier<ExportSettingsState> {
  @override
  ExportSettingsState build() => const ExportSettingsState();

  void setFormat(OutputFormat format) {
    state = state.copyWith(
      settings: EncodeSettings(
        format: format,
        quality: state.settings.quality,
        chroma420: state.settings.chroma420,
        maxEdge: state.settings.maxEdge,
      ),
    );
  }

  void setQuality(int quality) => state =
      state.copyWith(settings: state.settings.copyWith(quality: quality));

  void setChroma420(bool v) => state =
      state.copyWith(settings: state.settings.copyWith(chroma420: v));

  void setMaxEdge(int? edge) =>
      state = state.copyWith(settings: state.settings.copyWith(maxEdge: edge));

  void setStrategy(ConflictStrategy s) => state = state.copyWith(strategy: s);

  void setOutputDir(String dir) =>
      state = state.copyWith(outputDir: dir, replaceDir: true);
}

final exportSettingsProvider =
    NotifierProvider<ExportSettingsNotifier, ExportSettingsState>(
        ExportSettingsNotifier.new);

/// 导出运行状态（状态栏/对话框消费）。
class ExportRunState {
  const ExportRunState({this.progress, this.summary, this.gallerySaved});

  final JobProgress? progress;
  final JobSummary? summary;

  /// 移动端保存相册结果：null = 未适用（桌面/尚未保存）；>=0 = 成功张数。
  final int? gallerySaved;

  bool get running => progress != null && summary == null;
}

class ExportRunNotifier extends Notifier<ExportRunState> {
  @override
  ExportRunState build() => const ExportRunState();

  void setProgress(JobProgress p) =>
      state = ExportRunState(progress: p, gallerySaved: state.gallerySaved);

  void setSummary(JobSummary s) => state = ExportRunState(
      summary: s, gallerySaved: state.gallerySaved);

  void setGallerySaved(int saved) => state = ExportRunState(
      summary: state.summary, gallerySaved: saved);

  void reset() => state = const ExportRunState();
}

final exportRunProvider =
    NotifierProvider<ExportRunNotifier, ExportRunState>(ExportRunNotifier.new);
