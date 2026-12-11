// 照片库面板（04 §3 左栏 300px）：添加/拖放占位、网格缩略图、计数。
// 文件选择（file_selector）与拖放（desktop_drop）W5 B2 接入——本文件先立
// UI 与状态骨架（Riverpod 照片队列 + 选中）。

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import '../state.dart';

class PhotoLibraryPane extends ConsumerWidget {
  const PhotoLibraryPane({super.key});

  static const supportedExtensions = ['.jpg', '.jpeg', '.png', '.heic', '.heif'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photoLibraryProvider);
    final current = ref.watch(currentPhotoProvider);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(QfSpacing.md),
          child: Row(
            children: [
              AppButton(
                label: '添加照片',
                icon: Icons.add_photo_alternate_outlined,
                variant: AppButtonVariant.secondary,
                onPressed: () => _pickAndAdd(context, ref),
              ),
              const Spacer(),
              Text(
                '${photos.length} 张',
                style: TextStyle(
                  fontSize: QfTypography.labelSize,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant),
        Expanded(
          child: photos.isEmpty
              ? const EmptyState(
                  icon: Icons.collections_outlined,
                  message: '拖入照片，或点击「添加照片」',
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(QfSpacing.sm),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 96,
                    mainAxisSpacing: QfSpacing.sm,
                    crossAxisSpacing: QfSpacing.sm,
                    childAspectRatio: 1,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) {
                    final photo = photos[i];
                    final selected = photo.id == current;
                    return _PhotoTile(
                      photo: photo,
                      selected: selected,
                      onTap: () => ref
                          .read(currentPhotoProvider.notifier)
                          .select(photo.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _pickAndAdd(BuildContext context, WidgetRef ref) async {
    const typeGroup = XTypeGroup(
      label: '照片',
      extensions: supportedExtensions,
    );
    final files = await openFiles(acceptedTypeGroups: [typeGroup]);
    final items = <PhotoItem>[];
    for (final file in files) {
      if (!_supported(file.name)) continue;
      final bytes = await file.readAsBytes();
      items.add(PhotoItem(
        id: '${DateTime.now().microsecondsSinceEpoch}_${file.name}',
        bytes: bytes,
        displayName: file.name,
        filePath: file.path,
      ));
    }
    if (items.isNotEmpty && context.mounted) {
      ref.read(photoLibraryProvider.notifier).addAll(items);
      if (items.isNotEmpty) {
        ref.read(currentPhotoProvider.notifier).select(items.first.id);
      }
    }
  }

  bool _supported(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return supportedExtensions.contains(name.substring(dot).toLowerCase());
  }
}


class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.selected,
    required this.onTap,
  });

  final PhotoItem photo;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(QfRadius.md),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(QfRadius.md),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          image: DecorationImage(
            image: _decode(photo.bytes),
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }

  ImageProvider _decode(Uint8List bytes) => MemoryImage(bytes);
}

