// 输出设置 Tab（检查器）：格式 / 质量 / 冲突策略 / 输出目录 / 导出按钮。

import 'package:file_selector/file_selector.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/encode/encode_settings.dart';
import '../../core/storage/output_sink.dart';
import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../export_state.dart';

class OutputSettingsTab extends ConsumerWidget {
  const OutputSettingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(exportSettingsProvider);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(QfSpacing.lg),
      children: [
        const Text(
          '导出设置',
          style: TextStyle(
            fontSize: QfTypography.headingSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: QfSpacing.lg),
        const _SectionLabel('格式'),
        SegmentedControl<OutputFormat>(
          segments: const [
            (OutputFormat.jpeg, 'JPEG'),
            (OutputFormat.png, 'PNG'),
          ],
          value: state.settings.format,
          onChanged: (f) =>
              ref.read(exportSettingsProvider.notifier).setFormat(f),
        ),
        if (state.settings.format == OutputFormat.jpeg) ...[
          const SizedBox(height: QfSpacing.lg),
          _SectionLabel('质量（${state.settings.quality}）'),
          Slider(
            value: state.settings.quality.clamp(0, 100).toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            label: '${state.settings.quality}',
            onChanged: (v) => ref
                .read(exportSettingsProvider.notifier)
                .setQuality(v.round()),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text('4:2:0 色度抽样（体积更小）'),
            value: state.settings.chroma420,
            onChanged: (v) => ref
                .read(exportSettingsProvider.notifier)
                .setChroma420(v ?? state.settings.chroma420),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ],
        const SizedBox(height: QfSpacing.lg),
        const _SectionLabel('最大边长'),
        SegmentedControl<int?>(
          segments: const [
            (null, '原始'),
            (2048, '2048'),
            (4096, '4096'),
          ],
          value: state.settings.maxEdge,
          onChanged: (v) =>
              ref.read(exportSettingsProvider.notifier).setMaxEdge(v),
        ),
        const SizedBox(height: QfSpacing.lg),
        const _SectionLabel('文件名冲突'),
        SegmentedControl<ConflictStrategy>(
          segments: const [
            (ConflictStrategy.rename, '重命名'),
            (ConflictStrategy.overwrite, '覆盖'),
            (ConflictStrategy.skip, '跳过'),
          ],
          value: state.strategy,
          onChanged: (s) =>
              ref.read(exportSettingsProvider.notifier).setStrategy(s),
        ),
        const SizedBox(height: QfSpacing.lg),
        const _SectionLabel('输出目录'),
        Row(
          children: [
            Expanded(
              child: Text(
                state.outputDir ?? '默认（临时目录/LensMark）',
                style: TextStyle(
                  fontSize: QfTypography.captionSize,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () async {
                final dir = await getDirectoryPath(
                    confirmButtonText: '选择输出目录');
                if (dir != null) {
                  ref
                      .read(exportSettingsProvider.notifier)
                      .setOutputDir(dir);
                }
              },
              child: const Text('更改'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: QfSpacing.sm),
      child: Text(
        text,
        style: TextStyle(
          fontSize: QfTypography.labelSize,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
