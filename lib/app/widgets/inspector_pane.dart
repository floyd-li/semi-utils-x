// 检查器面板（04 §3 右栏 340px）：Tab 模板 | 输出（自定义切换）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/tokens.dart';
import '../state.dart';
import '../template_library_widget.dart';
import 'output_settings_tab.dart';
import 'template_json_editor.dart';

class InspectorPane extends ConsumerStatefulWidget {
  const InspectorPane({super.key});

  @override
  ConsumerState<InspectorPane> createState() => _InspectorPaneState();
}

class _InspectorPaneState extends ConsumerState<InspectorPane> {
  int _tab = 0;
  static const double _editorExpandedHeight = 280;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selection = ref.watch(templateSelectionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tab 头（SegmentedControl 视觉）
        Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              _tabHeader(context, 0, '模板'),
              _tabHeader(context, 1, '输出'),
            ],
          ),
        ),
        Expanded(
          child: _tab == 0
              ? Column(
                  children: [
                    Expanded(
                      child: TemplateLibraryWidget(
                          selectedName: selection?.name),
                    ),
                    const Divider(height: 1),
                    const SizedBox(
                      height: _editorExpandedHeight,
                      child: TemplateJsonEditor(),
                    ),
                  ],
                )
              : const OutputSettingsTab(),
        ),
      ],
    );
  }

  Widget _tabHeader(BuildContext context, int index, String label) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _tab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: QfSpacing.md),
          decoration: selected
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: scheme.primary, width: 2),
                  ),
                )
              : null,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: QfTypography.labelSize,
              fontWeight: FontWeight.w500,
              color: selected
                  ? scheme.primary
                  : scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}
