// TextSegmentList（04 §2.5）：段列表编辑——文本（含变量插入）、颜色、
// 粗体、高度%；增删、上下移。文本输入走 applyMerging（不逐字压撤销栈）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../design_system/tokens.dart';
import 'color_field.dart';
import 'variable_picker.dart';
import 'watermark_model.dart';

class TextSegmentList extends StatelessWidget {
  const TextSegmentList({
    super.key,
    required this.segments,
    required this.onChange,
  });

  final List<TextSegment> segments;
  final ValueChanged<List<TextSegment>> onChange;

  void _update(int i, TextSegment seg) {
    final next = [...segments];
    next[i] = seg;
    onChange(next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('文本段（${segments.length}）',
                style: const TextStyle(
                    fontSize: QfTypography.captionSize,
                    fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton.icon(
              onPressed: segments.length >= 32
                  ? null // 03 §5：text_segments ≤ 32
                  : () => onChange([
                        ...segments,
                        const TextSegment(text: ''),
                      ]),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('添加段', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        for (var i = 0; i < segments.length; i++)
          _SegmentRow(
            key: ValueKey('seg_$i'),
            index: i,
            segment: segments[i],
            canUp: i > 0,
            canDown: i < segments.length - 1,
            canDelete: segments.length > 1,
            onChanged: (s) => _update(i, s),
            onMoveUp: () {
              final next = [...segments];
              final tmp = next[i - 1];
              next[i - 1] = next[i];
              next[i] = tmp;
              onChange(next);
            },
            onMoveDown: () {
              final next = [...segments];
              final tmp = next[i + 1];
              next[i + 1] = next[i];
              next[i] = tmp;
              onChange(next);
            },
            onDelete: () =>
                onChange([...segments]..removeAt(i)),
          ),
      ],
    );
  }
}

class _SegmentRow extends StatefulWidget {
  const _SegmentRow({
    super.key,
    required this.index,
    required this.segment,
    required this.onChanged,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
    required this.canUp,
    required this.canDown,
    required this.canDelete,
  });

  final int index;
  final TextSegment segment;
  final ValueChanged<TextSegment> onChanged;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;
  final bool canUp;
  final bool canDown;
  final bool canDelete;

  @override
  State<_SegmentRow> createState() => _SegmentRowState();
}

class _SegmentRowState extends State<_SegmentRow> {
  late final TextEditingController _text;
  bool _focused = false;
  bool _showColor = false;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.segment.text);
  }

  @override
  void didUpdateWidget(covariant _SegmentRow old) {
    super.didUpdateWidget(old);
    // 非聚焦时同步外部状态（撤销/上下移会改外部）
    if (!_focused && widget.segment.text != _text.text) {
      _text.text = widget.segment.text;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final seg = widget.segment;
    return Container(
      margin: const EdgeInsets.only(bottom: QfSpacing.sm),
      padding: const EdgeInsets.all(QfSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(QfRadius.sm),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('段 ${widget.index + 1}',
                  style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurface.withValues(alpha: 0.6))),
              const Spacer(),
              _iconBtn(Icons.arrow_upward, widget.onMoveUp, widget.canUp),
              _iconBtn(Icons.arrow_downward, widget.onMoveDown, widget.canDown),
              _iconBtn(Icons.delete_outline, widget.onDelete, widget.canDelete),
            ],
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _text,
            minLines: 1,
            maxLines: 3,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            decoration: InputDecoration(
              isDense: true,
              hintText: '文本或 {{exif.XXX}} 表达式',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(QfRadius.sm)),
              suffixIcon: InkWell(
                onTap: () => showVariablePicker(context, (expr) {
                  final sel = _text.selection;
                  final base = _text.text;
                  final start =
                      sel.start >= 0 ? sel.start : base.length;
                  final end = sel.end >= 0 ? sel.end : base.length;
                  final next = base.replaceRange(start, end, expr);
                  _text.text = next;
                  _text.selection = TextSelection.collapsed(
                      offset: start + expr.length);
                  widget.onChanged(seg.copyWith(text: next));
                }),
                child: const Icon(Icons.code, size: 16),
              ),
            ),
            onTapOutside: (_) => _focused = false,
            onChanged: (v) {
              _focused = true;
              widget.onChanged(seg.copyWith(text: v));
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // 粗体
              InkWell(
                onTap: () => widget.onChanged(
                    seg.copyWith(isBold: !(seg.isBold ?? false))),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (seg.isBold ?? false)
                        ? scheme.primary.withValues(alpha: 0.14)
                        : scheme.surface,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('B',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: (seg.isBold ?? false)
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: (seg.isBold ?? false)
                            ? scheme.primary
                            : scheme.onSurface,
                      )),
                ),
              ),
              const SizedBox(width: 8),
              // 高度 %
              SizedBox(
                width: 64,
                child: TextField(
                  controller:
                      TextEditingController(text: seg.height?.toString() ?? ''),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '30%',
                    suffixText: '%',
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4)),
                  ),
                  style: const TextStyle(fontSize: 11),
                  onChanged: (v) {
                    final n = int.tryParse(v.replaceAll('%', ''));
                    widget.onChanged(seg.copyWith(height: n));
                  },
                ),
              ),
              const Spacer(),
              // 颜色展开
              InkWell(
                onTap: () => setState(() => _showColor = !_showColor),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  child: Row(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: templateColorToColor(seg.color) ??
                              Colors.transparent,
                          border: Border.all(color: scheme.outlineVariant),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 14),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_showColor) ...[
            const SizedBox(height: 6),
            ColorField(
              label: '段颜色',
              value: seg.color,
              onChanged: (v) =>
                  widget.onChanged(seg.copyWith(color: v.isEmpty ? null : v)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap, bool enabled) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(4),
      child: Icon(icon,
          size: 16,
          color: enabled
              ? scheme.onSurface.withValues(alpha: 0.7)
              : scheme.outline),
    );
  }
}
