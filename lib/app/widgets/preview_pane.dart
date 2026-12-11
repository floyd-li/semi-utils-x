// 预览面板（04 §3 中栏）：画布 + 底栏（切换/尺寸/EXIF 摘要）。
// 渲染防抖 120ms（04 §6）——经 template/photo 变化触发；W5 B2 接
// RenderEngine 真渲染，当前先渲染「原图 + 模板名」占位（避免阻塞开发）。

import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../state.dart';

class PreviewPane extends ConsumerWidget {
  const PreviewPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photoLibraryProvider);
    final currentId = ref.watch(currentPhotoProvider);
    final photo = photos.where((p) => p.id == currentId).firstOrNull;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: Container(
            color: scheme.surface,
            child: photo == null
                ? const EmptyState(
                    icon: Icons.image_outlined,
                    message: '选择左侧照片开始预览',
                  )
                : InteractiveViewer(
                    maxScale: 8,
                    child: Center(
                      child: Image.memory(photo.bytes, fit: BoxFit.contain),
                    ),
                  ),
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant),
        _PreviewFooter(photo: photo),
      ],
    );
  }
}

class _PreviewFooter extends StatelessWidget {
  const _PreviewFooter({required this.photo});

  final PhotoItem? photo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: QfSpacing.lg),
      child: Row(
        children: [
          Icon(Icons.photo_outlined,
              size: 14, color: scheme.onSurface.withValues(alpha: 0.6)),
          const SizedBox(width: QfSpacing.sm),
          Text(
            photo?.displayName ?? '—',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const Spacer(),
          if (photo case final photo?)
            FutureBuilder<(int, int)>(
              future: _dimensions(photo.bytes),
              builder: (context, snap) => Text(
                snap.data != null ? '${snap.data!.$1}×${snap.data!.$2}' : '',
                style: TextStyle(
                  fontSize: QfTypography.captionSize,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<(int, int)> _dimensions(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final size = (frame.image.width, frame.image.height);
    frame.image.dispose();
    return size;
  }
}
