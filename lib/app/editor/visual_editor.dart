// 可视化编辑主面板（W7；04 §3.1 检查器模板 Tab 的可视化模式）。
// 水印条族：SlotGrid 选槽 → TextSegmentList（文本槽）/ Logo 表达式（Logo 槽）
// → 条外观 ColorField。非水印模板显示引导（退回 JSON 高级模式）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/tokens.dart';
import 'color_field.dart';
import 'slot_grid.dart';
import 'template_editor_controller.dart';
import 'text_segment_list.dart';
import 'watermark_model.dart';

class VisualEditor extends ConsumerStatefulWidget {
  const VisualEditor({super.key});

  @override
  ConsumerState<VisualEditor> createState() => _VisualEditorState();
}

class _VisualEditorState extends ConsumerState<VisualEditor> {
  String _selectedSlot = 'left_top';

  /// 应用一次编辑（解析 → 修改 → 序列化 → apply）。
  void _mutate(void Function(WatermarkModel model) edit) {
    final result = ref.read(watermarkParseProvider);
    if (!result.ok) return;
    final model = result.model!;
    final doc = result.fullDoc;
    final idx = result.nodeIndex;
    if (doc == null) return;
    edit(model);
    ref.read(templateEditorProvider.notifier).apply(
        WatermarkModel.serialize(model, doc, idx));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final parse = ref.watch(watermarkParseProvider);

    if (!parse.ok) {
      return Padding(
        padding: const EdgeInsets.all(QfSpacing.md),
        child: Column(
          children: [
            Icon(Icons.info_outline,
                size: 28, color: scheme.onSurface.withValues(alpha: 0.4)),
            const SizedBox(height: QfSpacing.sm),
            Text(
              parse.error ?? '不可视化编辑',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: QfTypography.captionSize,
                  color: scheme.onSurface.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: QfSpacing.xs),
            const Text(
              '该模板请使用 JSON 高级模式编辑；\n可视化编辑支持水印条族模板。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: QfTypography.captionSize,
                  color: Color(0x8A000000)),
            ),
          ],
        ),
      );
    }

    final model = parse.model!;
    final slot = model.slots[_selectedSlot] ??
        WmTextSlot(key: _selectedSlot, segments: const []);
    final isLogoSlot = wmLogoSlotKeys.contains(_selectedSlot);

    return ListView(
      padding: const EdgeInsets.all(QfSpacing.md),
      children: [
        // 撤销重做行
        _undoRow(context),
        const SizedBox(height: QfSpacing.sm),
        // 槽位示意
        SlotGrid(
          model: model,
          selected: _selectedSlot,
          onSelect: (k) => setState(() => _selectedSlot = k),
        ),
        const SizedBox(height: QfSpacing.md),
        // 选中槽编辑区
        Text(
          isLogoSlot ? 'Logo 槽：$_selectedSlot' : '文本槽：$_selectedSlot',
          style: const TextStyle(
              fontSize: QfTypography.captionSize,
              fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: QfSpacing.sm),
        if (isLogoSlot)
          _logoEditor(context, model, _selectedSlot)
        else ...[
          TextSegmentList(
            segments: slot.segments,
            onChange: (next) => _mutate((m) => m.writeSlot(_selectedSlot, next)),
          ),
        ],
        const Divider(height: QfSpacing.lg),
        // 条外观
        const Text('条外观',
            style: TextStyle(
                fontSize: QfTypography.captionSize,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: QfSpacing.sm),
        ColorField(
          label: '条背景色',
          value: model.barColor,
          onChanged: (v) => _mutate((m) => m.barColor = v.isEmpty ? null : v),
        ),
        const SizedBox(height: QfSpacing.sm),
        ColorField(
          label: '分隔线颜色',
          value: model.delimiterColor,
          onChanged: (v) =>
              _mutate((m) => m.delimiterColor = v.isEmpty ? null : v),
        ),
        const SizedBox(height: QfSpacing.sm),
        _rightAlignmentField(context, model),
        const SizedBox(height: QfSpacing.lg),
      ],
    );
  }

  Widget _undoRow(BuildContext context) {
    final editor = ref.watch(templateEditorProvider);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        const Text('可视化编辑',
            style: TextStyle(
                fontSize: QfTypography.captionSize,
                fontWeight: FontWeight.w600)),
        const Spacer(),
        InkWell(
          onTap: editor.canUndo
              ? () => ref.read(templateEditorProvider.notifier).undo()
              : null,
          child: Icon(Icons.undo,
              size: 18,
              color: editor.canUndo
                  ? scheme.onSurface
                  : scheme.outline),
        ),
        const SizedBox(width: QfSpacing.md),
        InkWell(
          onTap: editor.canRedo
              ? () => ref.read(templateEditorProvider.notifier).redo()
              : null,
          child: Icon(Icons.redo,
              size: 18,
              color: editor.canRedo
                  ? scheme.onSurface
                  : scheme.outline),
        ),
      ],
    );
  }

  Widget _logoEditor(BuildContext context, WatermarkModel model, String key) {
    final controller = TextEditingController(text: model.logo(key) ?? '');
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          maxLines: 2,
          style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Logo 路径或表达式，如 {{auto_logo()}}；留空 = 无 Logo',
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(QfRadius.sm)),
          ),
          onChanged: (v) => _mutate((m) => m.setLogo(key, v)),
        ),
        const SizedBox(height: QfSpacing.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => _mutate((m) => m.setLogo(key, '{{auto_logo()|replace(\'\\\\\', \'/\')}}')),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('设为自动品牌 Logo',
                  style: TextStyle(
                      fontSize: 11, color: scheme.primary)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _rightAlignmentField(BuildContext context, WatermarkModel model) {
    final options = ['left', 'center', 'end'];
    final current = model.rightAlignment ?? 'end';
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Text('右组对齐',
            style: TextStyle(
                fontSize: QfTypography.captionSize,
                color: scheme.onSurface.withValues(alpha: 0.7))),
        const Spacer(),
        SegmentedButton<String>(
          segments: [
            for (final o in options)
              ButtonSegment(value: o, label: Text(o, style: const TextStyle(fontSize: 11))),
          ],
          selected: {options.contains(current) ? current : 'end'},
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onSelectionChanged: (s) =>
              _mutate((m) => m.rightAlignment = s.first),
        ),
      ],
    );
  }
}
