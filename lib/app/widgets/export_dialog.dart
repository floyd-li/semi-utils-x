// 导出对话框（04 §4.4）：运行进度 / 结果汇总 / 取消。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/jobs/job_models.dart';
import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../export_controller.dart';
import '../export_state.dart';
import '../state.dart';

/// 打开导出对话框并执行（工具栏「导出」按钮调用）。
Future<void> showExportDialog(BuildContext context, WidgetRef ref) async {
  final template = ref.read(templateSelectionProvider);
  if (template == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('请先选择模板')),
    );
    return;
  }
  final photos = ref.read(photoLibraryProvider);
  if (photos.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('请先添加照片')),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _ExportDialog(templateJson: template.json),
  );
}

class _ExportDialog extends ConsumerStatefulWidget {
  const _ExportDialog({required this.templateJson});

  final String templateJson;

  @override
  ConsumerState<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends ConsumerState<_ExportDialog> {
  JobSummary? _summary;

  @override
  void initState() {
    super.initState();
    // initState 里同步跑导出会改 provider（reset/setProgress）——Riverpod
    // 调试检查拦截「widget tree building 期间修改 provider」→ 延后一帧启动
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _start();
    });
  }

  Future<void> _start() async {
    final summary = await runExport(ref, templateJson: widget.templateJson);
    if (mounted) setState(() => _summary = summary);
  }

  @override
  Widget build(BuildContext context) {
    final runState = ref.watch(exportRunProvider);
    final scheme = Theme.of(context).colorScheme;
    final succeededPaths = [
      if (_summary != null)
        for (final r in _summary!.results)
          if (r.succeeded) r.path!,
    ];

    return AlertDialog(
      title: const Text('导出'),
      content: SizedBox(
        width: 380,
        child: _summary != null ? _buildResult(scheme) : _buildProgress(runState),
      ),
      actions: [
        if (_summary != null) ...[
          if (succeededPaths.isNotEmpty)
            TextButton.icon(
              onPressed: () => SharePlus.instance.share(ShareParams(
                files: [for (final p in succeededPaths) XFile(p)],
                text: 'LensMark 水印照片',
              )),
              icon: const Icon(Icons.ios_share),
              label: const Text('分享'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('完成'),
          ),
        ] else
          TextButton(
            onPressed: () {
              ref.read(activeJobProvider.notifier).set(null);
              Navigator.of(context).pop();
            },
            child: const Text('取消'),
          ),
      ],
    );
  }

  Widget _buildProgress(ExportRunState runState) {
    final p = runState.progress;
    if (p == null) {
      // 首张 progress 回调前（字体装载/首帧解码）：不确定进度条 + 状态文案
      return const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(),
          SizedBox(height: QfSpacing.md),
          Text('准备中…', style: TextStyle(fontSize: QfTypography.bodySize)),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${p.current} / ${p.total} — ${p.name}',
          style: const TextStyle(fontSize: QfTypography.bodySize),
        ),
        const SizedBox(height: QfSpacing.md),
        QfProgressBar(value: p.fraction),
        const SizedBox(height: QfSpacing.sm),
        Row(
          children: [
            Text(
              p.phaseLabel,
              style: TextStyle(
                fontSize: QfTypography.captionSize,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
              ),
            ),
            const Spacer(),
            Text(
              '${(p.fraction * 100).round()}%',
              style: const TextStyle(
                  fontSize: QfTypography.captionSize,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(ColorScheme scheme) {
    final s = _summary!;
    final gallerySaved = ref.watch(exportRunProvider).gallerySaved;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.state == JobState.cancelled
              ? '已取消'
              : '完成：${s.succeeded} 成功 / ${s.failed} 失败',
          style: const TextStyle(fontSize: QfTypography.headingSize),
        ),
        if (gallerySaved != null && gallerySaved >= 0) ...[
          const SizedBox(height: QfSpacing.sm),
          Text(
            gallerySaved > 0
                ? '已保存到相册「LensMark」$gallerySaved 张'
                : '保存相册失败（未授权或被拒）',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: gallerySaved > 0
                  ? scheme.primary
                  : scheme.error,
            ),
          ),
        ],
        const SizedBox(height: QfSpacing.md),
        for (final r in s.results.take(8))
          Text(
            '${r.succeeded ? "✓" : "✗"} ${r.name}'
            '${r.succeeded ? "" : " — ${r.reason}"}',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: r.succeeded
                  ? scheme.onSurface.withValues(alpha: 0.8)
                  : scheme.error,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        if (s.results.length > 8)
          Text(
            '… 共 ${s.results.length} 项',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
      ],
    );
  }
}
