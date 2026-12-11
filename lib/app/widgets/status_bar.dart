// 状态栏（04 §3 底栏）：应用状态 / 照片计数 / 模板名。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens.dart';
import '../state.dart';

class StatusBar extends ConsumerWidget {
  const StatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final photos = ref.watch(photoLibraryProvider);
    final template = ref.watch(templateSelectionProvider);

    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: QfSpacing.lg),
      child: Row(
        children: [
          Text(
            '就绪',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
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
