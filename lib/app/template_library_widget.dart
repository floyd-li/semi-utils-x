// 模板库列表（检查器模板 Tab；04 §2.5 TemplateGallery 简化版——列表先行）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/template_library.dart';
import '../../design_system/tokens.dart';
import 'state.dart';

class TemplateLibraryWidget extends ConsumerWidget {
  const TemplateLibraryWidget({super.key, this.selectedName});

  final String? selectedName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final entriesAsync = ref.watch(builtInTemplatesProvider);
    final entries = entriesAsync.value;
    if (entries == null || entries.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListView.builder(
      padding: const EdgeInsets.all(QfSpacing.sm),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        final selected = entry.name == selectedName;
        return Padding(
          padding: const EdgeInsets.only(bottom: QfSpacing.sm),
          child: InkWell(
            borderRadius: BorderRadius.circular(QfRadius.md),
            onTap: () {
              ref.read(templateSelectionProvider.notifier).select(
                    TemplateSelection(name: entry.name, json: entry.json),
                  );
            },
            child: Container(
              padding: const EdgeInsets.all(QfSpacing.md),
              decoration: BoxDecoration(
                color: selected
                    ? scheme.primary.withValues(alpha: 0.12)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(QfRadius.md),
                border: Border.all(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.style_outlined,
                    size: 18,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                  const SizedBox(width: QfSpacing.md),
                  Expanded(
                    child: Text(
                      entry.name,
                      style: TextStyle(
                        fontSize: QfTypography.bodySize,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check, size: 16, color: scheme.primary),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
