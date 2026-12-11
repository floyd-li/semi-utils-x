// SlotGrid（04 §2.5）：水印条缩略示意——4 文本槽 + 3 Logo 槽可点选。
// 布局对照 watermark 处理器：条内 左组（左Logo+左文本块）/ 分隔线 / 右组（右文本+右Logo）/ 中央 Logo。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../design_system/tokens.dart';
import 'color_field.dart';
import 'watermark_model.dart';

class SlotGrid extends StatelessWidget {
  const SlotGrid({
    super.key,
    required this.model,
    required this.selected,
    required this.onSelect,
  });

  final WatermarkModel model;
  final String selected; // 当前选中槽 key（文本槽或 Logo 槽）
  final ValueChanged<String> onSelect;

  bool _hasText(String key) => model.slots[key]?.segments.isNotEmpty ?? false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bar = templateColorToColor(model.barColor) ??
        (model.barColor?.toLowerCase() == 'transparent'
            ? Colors.transparent
            : Colors.white);
    final delim = templateColorToColor(model.delimiterColor) ?? Colors.black;

    Widget slotCell(String key, String label,
        {bool isLogo = false, double flex = 1}) {
      final isSel = selected == key;
      final filled =
          isLogo ? (model.logo(key) != null) : _hasText(key);
      return Expanded(
        flex: flex.toInt(),
        child: InkWell(
          borderRadius: BorderRadius.circular(QfRadius.sm),
          onTap: () => onSelect(key),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: isSel
                  ? scheme.primary.withValues(alpha: 0.14)
                  : scheme.surface,
              borderRadius: BorderRadius.circular(QfRadius.sm),
              border: Border.all(
                color: isSel ? scheme.primary : scheme.outlineVariant,
                width: isSel ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isLogo ? Icons.image_outlined : Icons.text_fields,
                  size: 14,
                  color: filled ? scheme.primary : scheme.outline,
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(QfSpacing.sm),
      decoration: BoxDecoration(
        color: bar,
        borderRadius: BorderRadius.circular(QfRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          // 中央 Logo（满宽小条示意）
          slotCell('center_logo', '中央 Logo', isLogo: true),
          const SizedBox(height: 4),
          // 主行：左 Logo | 左上/左下 | 分隔线 | 右上/右下 | 右 Logo
          Row(
            children: [
              slotCell('left_logo', '左 Logo', isLogo: true),
              const SizedBox(width: 4),
              slotCell('left_top', '左上', flex: 3),
              const SizedBox(width: 4),
              slotCell('left_bottom', '左下', flex: 3),
              // 分隔线示意
              Container(
                width: 2,
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: delim.withValues(alpha: 0.8),
              ),
              slotCell('right_top', '右上', flex: 3),
              const SizedBox(width: 4),
              slotCell('right_bottom', '右下', flex: 3),
              const SizedBox(width: 4),
              slotCell('right_logo', '右 Logo', isLogo: true),
            ],
          ),
        ],
      ),
    );
  }
}
