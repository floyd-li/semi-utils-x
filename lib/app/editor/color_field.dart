// ColorField（04 §2.5）：色块 + HEX 输入 + 预设 12 色。
// 模板颜色值兼容：名称（black/white…）与 #RRGGBB(/AA)；元组等异形值
// 原样透传（显示为文本，不可拾色）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../design_system/tokens.dart';

/// 预设 12 色（黑白灰 + 常用强调色，与 Quiet Frame 中性色系协调）。
const kColorPresets = [
  '#FFFFFF',
  '#F5F5F4',
  '#D8D8D6',
  '#A8A29E',
  '#57534E',
  '#242424',
  '#000000',
  '#B45309',
  '#DC2626',
  '#15803D',
  '#2563EB',
  '#7C3AED',
];

/// 模板颜色值 → 显示用 Color（不可解析返回 null）。
Color? templateColorToColor(String? value) {
  if (value == null) return null;
  final v = value.trim().toLowerCase();
  final named = {
    'black': const Color(0xFF000000),
    'white': const Color(0xFFFFFFFF),
    'red': const Color(0xFFFF0000),
    'green': const Color(0xFF008000),
    'blue': const Color(0xFF0000FF),
    'yellow': const Color(0xFFFFFF00),
    'gray': const Color(0xFF808080),
    'grey': const Color(0xFF808080),
    'orange': const Color(0xFFFFA500),
    'transparent': const Color(0x00000000),
  }[v];
  if (named != null) return named;
  final hex = RegExp(r'^#?([0-9a-f]{6}|[0-9a-f]{8})$').firstMatch(v);
  if (hex == null) return null;
  final digits = hex.group(1)!;
  final argb = digits.length == 6 ? 'FF$digits' : digits;
  return Color(int.parse(argb, radix: 16));
}

/// 是否可拾色编辑（名称/hex 可；元组字符串不可）。
bool isEditableColor(String? value) =>
    value == null || templateColorToColor(value) != null;

class ColorField extends StatefulWidget {
  const ColorField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  State<ColorField> createState() => _ColorFieldState();
}

class _ColorFieldState extends State<ColorField> {
  late TextEditingController _hex;
  bool _editingHex = false;

  @override
  void initState() {
    super.initState();
    _hex = TextEditingController(text: widget.value ?? '');
  }

  @override
  void didUpdateWidget(covariant ColorField old) {
    super.didUpdateWidget(old);
    if (!_editingHex && widget.value != _hex.text) {
      _hex.text = widget.value ?? '';
    }
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editable = isEditableColor(widget.value);
    final swatch = templateColorToColor(widget.value) ?? Colors.transparent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: TextStyle(
                fontSize: QfTypography.captionSize,
                color: scheme.onSurface.withValues(alpha: 0.7))),
        const SizedBox(height: QfSpacing.xs),
        Row(
          children: [
            // 色块（点击 = 循环预设；不可拾色值禁用）
            InkWell(
              borderRadius: BorderRadius.circular(QfRadius.sm),
              onTap: editable
                  ? () {
                      final idx = kColorPresets.indexOf(
                          (widget.value ?? '').toUpperCase());
                      final next =
                          kColorPresets[(idx + 1) % kColorPresets.length];
                      widget.onChanged(next);
                    }
                  : null,
              child: Container(
                width: 36,
                height: 28,
                decoration: BoxDecoration(
                  color: swatch,
                  border: Border.all(color: scheme.outlineVariant),
                  borderRadius: BorderRadius.circular(QfRadius.sm),
                ),
                child: editable
                    ? null
                    : const Icon(Icons.lock_outline, size: 14),
              ),
            ),
            const SizedBox(width: QfSpacing.sm),
            // HEX/名称输入
            Expanded(
              child: SizedBox(
                height: 28,
                child: TextField(
                  controller: _hex,
                  enabled: editable,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '#RRGGBB 或 black/white',
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 6),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(QfRadius.sm)),
                  ),
                  onChanged: (v) {
                    _editingHex = true;
                    final trimmed = v.trim();
                    if (trimmed.isEmpty) return; // 空输入不写回（等失焦/清空语义）
                    if (isEditableColor(trimmed)) widget.onChanged(trimmed);
                  },
                  onSubmitted: (v) {
                    _editingHex = false;
                    final trimmed = v.trim();
                    if (trimmed.isEmpty) widget.onChanged('');
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: QfSpacing.xs),
        // 预设 12 色
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final c in kColorPresets)
              InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  _editingHex = false;
                  _hex.text = c;
                  widget.onChanged(c);
                },
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: templateColorToColor(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (widget.value ?? '').toUpperCase() == c
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: (widget.value ?? '').toUpperCase() == c ? 2 : 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
