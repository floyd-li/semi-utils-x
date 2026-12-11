// 检查器面板（04 §3 右栏 340px）：Tab 模板 | 输出。
// B1 骨架：模板 Tab = 内置模板库列表（选择即切换）；输出 Tab = 格式/质量占位。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens.dart';
import '../state.dart';
import '../template_library_widget.dart';

class InspectorPane extends ConsumerWidget {
  const InspectorPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(templateSelectionProvider);
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabBar(
            tabs: [Tab(text: '模板'), Tab(text: '输出')],
            indicatorSize: TabBarIndicatorSize.tab,
          ),
          Expanded(
            child: TabBarView(
              children: [
                TemplateLibraryWidget(
                  selectedName: selection?.name,
                ),
                const _OutputTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OutputTab extends StatelessWidget {
  const _OutputTab();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(QfSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '导出设置',
            style: TextStyle(
              fontSize: QfTypography.headingSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: QfSpacing.md),
          Text(
            '格式 / 质量 / 命名 / 位置 — W5 B2 接线',
            style: TextStyle(
              fontSize: QfTypography.bodySize,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}
