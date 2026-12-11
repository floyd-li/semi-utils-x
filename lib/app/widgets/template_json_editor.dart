// 模板 JSON 编辑器（高级模式；03 §1 原则：可视化编辑器只覆盖水印条族，
// 其余模板以 JSON 编辑兼容运行）。含实时校验（Validator + 求值冒烟）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/storage/user_templates.dart';
import '../../core/template/json_codec.dart';
import '../../core/template/validator.dart';
import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../state.dart';

/// JSON 编辑器（检查器模板 Tab 底部；展开/收起）。
class TemplateJsonEditor extends ConsumerStatefulWidget {
  const TemplateJsonEditor({super.key});

  @override
  ConsumerState<TemplateJsonEditor> createState() =>
      _TemplateJsonEditorState();
}

class _TemplateJsonEditorState extends ConsumerState<TemplateJsonEditor> {
  final _controller = TextEditingController();
  final _validator = const TemplateValidator();
  final _codec = const TemplateJsonCodec();
  bool _expanded = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selection = ref.watch(templateSelectionProvider);
    final userTemplates = ref.watch(userTemplatesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 编辑区入口
        InkWell(
          onTap: () {
            setState(() {
              _expanded = !_expanded;
              if (_expanded && _controller.text.isEmpty && selection != null) {
                _controller.text = selection.json;
              }
            });
          },
          child: Container(
            padding:
                const EdgeInsets.symmetric(vertical: QfSpacing.sm, horizontal: QfSpacing.md),
            child: Row(
              children: [
                Icon(Icons.code, size: 16, color: scheme.onSurface.withValues(alpha: 0.6)),
                const SizedBox(width: QfSpacing.sm),
                Text(
                  _expanded ? '收起 JSON 编辑器' : '高级：编辑 JSON',
                  style: TextStyle(
                    fontSize: QfTypography.labelSize,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const Spacer(),
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(QfSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _controller,
                  maxLines: 10,
                  style: const TextStyle(
                    fontSize: QfTypography.captionSize,
                    fontFamily: 'Roboto',
                  ),
                  onChanged: (text) {
                    setState(() {
                      _error = _validate(text);
                    });
                  },
                  decoration: InputDecoration(
                    hintText: '粘贴或编辑模板 JSON…',
                    errorText: _error,
                  ),
                ),
                const SizedBox(height: QfSpacing.sm),
                Row(
                  children: [
                    AppButton(
                      label: '保存为用户模板',
                      icon: Icons.save_outlined,
                      variant: AppButtonVariant.secondary,
                      onPressed: _error == null && selection != null
                          ? () => _saveAs(context, ref)
                          : null,
                    ),
                  ],
                ),
                if (userTemplates.isNotEmpty) ...[
                  const SizedBox(height: QfSpacing.md),
                  Text(
                    '我的模板（${userTemplates.length}）',
                    style: TextStyle(
                      fontSize: QfTypography.labelSize,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  for (final t in userTemplates)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(t.name,
                          style: const TextStyle(fontSize: QfTypography.bodySize)),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () => ref
                            .read(userTemplatesProvider.notifier)
                            .delete(t.id),
                      ),
                      onTap: () {
                        ref.read(templateSelectionProvider.notifier).select(
                            TemplateSelection(name: t.name, json: t.json));
                      },
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// 校验：结构合法（Validator）+ JSON 可解析（Codec）。
  String? _validate(String text) {
    if (text.trim().isEmpty) return null;
    final violations = _validator.validateText(text);
    if (violations.isNotEmpty) {
      return violations.map((v) => v.toString()).join('；');
    }
    try {
      _codec.decode(text);
      return null;
    } on TemplateError catch (e) {
      return e.message;
    }
  }

  Future<void> _saveAs(BuildContext context, WidgetRef ref) async {
    final selection = ref.read(templateSelectionProvider);
    if (selection == null) return;
    final name =
        deriveCopyName(selection.name);
    final entry =
        await ref.read(userTemplatesProvider.notifier).save(name, _controller.text);
    ref
        .read(templateSelectionProvider.notifier)
        .select(TemplateSelection(name: entry.name, json: entry.json));
  }
}
