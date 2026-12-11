// 基础组件（04 §2.5）：AppButton / SegmentedControl / EmptyState / ProgressBar。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'tokens.dart';

/// 主按钮变体（04 §2.5；高度 36 桌面）。
enum AppButtonVariant { primary, secondary, ghost, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (variant) {
      case AppButtonVariant.primary:
        return FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(label),
        );
      case AppButtonVariant.secondary:
        return OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(label),
        );
      case AppButtonVariant.ghost:
        return TextButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(label),
        );
      case AppButtonVariant.danger:
        return FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onPrimary,
          ),
          icon: Icon(icon, size: 16),
          label: Text(label),
        );
    }
  }
}

/// 分段控件（2–4 段；选中 = accent/soft 背景 + accent 文字）。
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<(T value, String label)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(QfRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label) in segments)
            InkWell(
              borderRadius: BorderRadius.circular(QfRadius.md),
              onTap: v == value ? null : () => onChanged(v),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 6),
                decoration: v == value
                    ? BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(QfRadius.md),
                      )
                    : null,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: QfTypography.labelSize,
                    fontWeight: FontWeight.w500,
                    color: v == value
                        ? scheme.primary
                        : scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 空态（照片库/预览占位）。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actions,
  });

  final IconData icon;
  final String message;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: scheme.outline),
          const SizedBox(height: QfSpacing.md),
          Text(
            message,
            style: TextStyle(
              color: scheme.onSurface.withValues(alpha: 0.6),
              fontSize: QfTypography.bodySize,
            ),
          ),
          if (actions != null) ...[
            const SizedBox(height: QfSpacing.lg),
            Wrap(
              spacing: QfSpacing.sm,
              children: actions!,
            ),
          ],
        ],
      ),
    );
  }
}

/// 线性进度（状态栏用；ETA 文本由上层组合）。
class QfProgressBar extends StatelessWidget {
  const QfProgressBar({super.key, required this.value});

  /// 0..1；null = 不确定进度（往复动画）。
  final double? value;

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(QfRadius.sm),
      child: LinearProgressIndicator(value: value, minHeight: 3),
    );
  }
}
