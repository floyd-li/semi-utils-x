// 桌面主窗口（04 §4.1）：Toolbar + 三栏（照片库 300 / 预览自适应 / 检查器 340）
// + StatusBar。≥1200 三栏固定；800–1199 两栏（检查器可切换）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/template_library.dart';
import '../design_system/tokens.dart';
import '../design_system/widgets.dart';
import 'state.dart';
import 'widgets/export_dialog.dart';
import 'widgets/inspector_pane.dart';
import 'widgets/photo_library_pane.dart';
import 'widgets/preview_pane.dart';
import 'widgets/status_bar.dart';

class DesktopShell extends ConsumerWidget {
  const DesktopShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.of(context).size.width;
    final inspectorVisible = width >= 1000;

    return Scaffold(
      body: Column(
        children: [
          const AppToolbar(),
          Divider(height: 1, color: scheme.outlineVariant),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 300,
                  child: Container(
                    color: scheme.surface,
                    child: const PhotoLibraryPane(),
                  ),
                ),
                VerticalDivider(width: 1, color: scheme.outlineVariant),
                const Expanded(child: PreviewPane()),
                if (inspectorVisible) ...[
                  VerticalDivider(width: 1, color: scheme.outlineVariant),
                  SizedBox(
                    width: 340,
                    child: Container(
                      color: scheme.surface,
                      child: const InspectorPane(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          const StatusBar(),
        ],
      ),
    );
  }
}

/// 顶栏（04 §3）：品牌 · 模板选择 · 主题切换 · 导出占位（B2 接线）。
class AppToolbar extends ConsumerWidget {
  const AppToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: QfSpacing.lg),
      child: Row(
        children: [
          Text(
            'LensMark',
            style: TextStyle(
              fontSize: QfTypography.headingSize,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: QfSpacing.xl),
          const _TemplatePicker(),
          const Spacer(),
          AppButton(
            label: '导出',
            icon: Icons.ios_share,
            onPressed: () => showExportDialog(context, ref),
          ),
          const SizedBox(width: QfSpacing.lg),
          const _ThemeToggle(),
        ],
      ),
    );
  }
}

class _TemplatePicker extends ConsumerWidget {
  const _TemplatePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(templateSelectionProvider);
    final entries = ref.watch(builtInTemplatesProvider).value ?? const [];
    return DropdownMenu<String>(
      initialSelection:
          entries.where((e) => e.name == selection?.name).firstOrNull?.id,
      width: 220,
      requestFocusOnTap: false,
      enableSearch: false,
      hintText: selection?.name ?? '选择模板',
      dropdownMenuEntries: [
        for (final e in entries)
          DropdownMenuEntry(value: e.id, label: e.name),
      ],
      onSelected: (id) async {
        if (id == null) return;
        final entry = await TemplateLibrary.loadBuiltIn(id);
        ref
            .read(templateSelectionProvider.notifier)
            .select(TemplateSelection(name: entry.name, json: entry.json));
      },
    );
  }
}

class _ThemeToggle extends ConsumerWidget {
  const _ThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return SegmentedControl<ThemeModePref>(
      segments: const [
        (ThemeModePref.system, '系统'),
        (ThemeModePref.light, '亮'),
        (ThemeModePref.dark, '暗'),
      ],
      value: mode,
      onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
    );
  }
}
