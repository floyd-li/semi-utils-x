// 应用状态（Riverpod）：主题模式 / 照片队列 / 当前模板 / 导出设置。

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'persistence.dart';

/// 主题模式（跟随系统为默认，04 §7）。
enum ThemeModePref { system, light, dark }

class ThemeModeNotifier extends Notifier<ThemeModePref> {
  @override
  ThemeModePref build() => ThemeModePref.system;

  void set(ThemeModePref mode) {
    state = mode;
    AppPersistence().saveTheme(mode);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeModePref>(ThemeModeNotifier.new);

/// 照片队列项（字节在内存；缩略图按需生成——W5 B2）。
/// [assetId] 为 MediaStore/PHAsset id——生命周期恢复时重读字节用。
class PhotoItem {
  const PhotoItem({
    required this.id,
    required this.bytes,
    required this.displayName,
    this.filePath,
    this.assetId,
  });

  final String id;
  final Uint8List bytes;
  final String displayName;
  final String? filePath;
  final String? assetId;
}

class PhotoLibraryNotifier extends Notifier<List<PhotoItem>> {
  @override
  List<PhotoItem> build() => const [];

  void _persist() {
    final current = ref.read(currentPhotoProvider);
    AppPersistence().saveQueue(state, current);
  }

  void addAll(Iterable<PhotoItem> items) {
    state = [...state, ...items];
    _persist();
  }

  void remove(String id) {
    state = state.where((p) => p.id != id).toList();
    _persist();
  }

  void clear() {
    state = const [];
    _persist();
  }
}

final photoLibraryProvider =
    NotifierProvider<PhotoLibraryNotifier, List<PhotoItem>>(
        PhotoLibraryNotifier.new);

/// 当前选中照片（预览目标）。
class CurrentPhotoNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) {
    state = id;
    AppPersistence().saveQueue(ref.read(photoLibraryProvider), id);
  }
}

final currentPhotoProvider =
    NotifierProvider<CurrentPhotoNotifier, String?>(CurrentPhotoNotifier.new);

/// 当前模板（JSON 文本 + 显示名；编辑器 B2 接管后含修改态）。
class TemplateSelection {
  const TemplateSelection({required this.name, required this.json});

  final String name;
  final String json;
}

class TemplateSelectionNotifier extends Notifier<TemplateSelection?> {
  @override
  TemplateSelection? build() => null;

  void select(TemplateSelection selection) {
    state = selection;
    AppPersistence().saveTemplate(selection.name);
  }
}

final templateSelectionProvider =
    NotifierProvider<TemplateSelectionNotifier, TemplateSelection?>(
        TemplateSelectionNotifier.new);
