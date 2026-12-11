// 状态栏（04 §3 底栏）：应用状态 / 照片计数 / 模板名。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../export_state.dart';
import '../state.dart' as app;

class StatusBar extends ConsumerWidget {
  const StatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final photos = ref.watch(app.photoLibraryProvider);
    final template = ref.watch(app.templateSelectionProvider);
    final run = ref.watch(exportRunProvider);
    final running = run.running;
    final progress = run.progress;

    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: QfSpacing.lg),
      child: Row(
        children: [
          Text(
            running ? '导出中…' : '就绪',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(width: QfSpacing.lg),
          if (running && progress != null) ...[
            const Expanded(child: QfProgressBar(value: null)),
            const SizedBox(width: QfSpacing.lg),
          ],
          const Spacer(),
          Text(
            '${photos.length} 张 · 模板：${template?.name ?? '未选择'}',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}
