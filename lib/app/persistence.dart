// 生命周期持久化：切后台/进程被杀后的状态恢复（W6 真机项）。
// 策略：照片字节不入库（几 MB/张）——只存 MediaStore asset id，
// 恢复时经 photo_manager 重读 originBytes；照片被删则跳过该项。
// 模板只存名字（内置按 assets 恢复 JSON）。

import 'dart:convert';

import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/template_library.dart';
import 'state.dart';

/// 持久化记录（队列元数据）。
class PersistedPhoto {
  const PersistedPhoto({required this.assetId, required this.name});

  final String assetId;
  final String name;

  Map<String, dynamic> toJson() => {'id': assetId, 'name': name};

  factory PersistedPhoto.fromJson(Map<String, dynamic> json) => PersistedPhoto(
        assetId: json['id'] as String,
        name: json['name'] as String,
      );
}

/// 恢复结果（queue 重读后的完整状态）。
class RestoredState {
  const RestoredState({
    required this.photos,
    this.currentAssetId,
    this.template,
  });

  final List<PhotoItem> photos;
  final String? currentAssetId;
  final TemplateSelection? template;
}

class AppPersistence {
  static const _kPhotos = 'restore.photos';
  static const _kCurrent = 'restore.currentAssetId';
  static const _kTemplate = 'restore.templateName';
  static const _kTheme = 'restore.themeMode';

  static AppPersistence? _instance;
  factory AppPersistence() => _instance ??= AppPersistence._();
  AppPersistence._();

  Future<SharedPreferences> get _sp => SharedPreferences.getInstance();

  // ---- 队列 ----

  Future<void> saveQueue(List<PhotoItem> photos, String? currentId) async {
    final sp = await _sp;
    final list = [
      for (final p in photos)
        if (p.assetId != null)
          PersistedPhoto(assetId: p.assetId!, name: p.displayName).toJson(),
    ];
    await sp.setString(_kPhotos, jsonEncode(list));
    await sp.setString(_kCurrent, currentId ?? '');
  }

  // ---- 模板 ----

  Future<void> saveTemplate(String? name) async {
    final sp = await _sp;
    await sp.setString(_kTemplate, name ?? '');
  }

  // ---- 主题 ----

  Future<void> saveTheme(ThemeModePref mode) async {
    final sp = await _sp;
    await sp.setString(_kTheme, mode.name);
  }

  // ---- 读取 ----

  Future<ThemeModePref?> loadTheme() async {
    final sp = await _sp;
    final raw = sp.getString(_kTheme);
    return ThemeModePref.values
        .where((m) => m.name == raw)
        .firstOrNull;
  }

  /// 恢复队列：asset id → 重读 originBytes（被删/无权限的跳过）。
  /// 同时解析模板（按名字在内置库中找；找不到返回 null——UI 引导重选）。
  Future<RestoredState?> load() async {
    final sp = await _sp;
    final raw = sp.getString(_kPhotos);
    if (raw == null) return null;

    final records = [
      for (final j in jsonDecode(raw) as List)
        PersistedPhoto.fromJson(j as Map<String, dynamic>),
    ];
    final photos = <PhotoItem>[];
    var currentAssetId = sp.getString(_kCurrent);
    if (currentAssetId != null && currentAssetId.isEmpty) {
      currentAssetId = null; // 空串脏数据（历史写入）当 null 处理
    }
    for (final r in records) {
      try {
        final asset = await AssetEntity.fromId(r.assetId);
        final bytes = await asset?.originBytes;
        if (bytes == null) continue;
        photos.add(PhotoItem(
          id: 'asset_${r.assetId}_${DateTime.now().microsecondsSinceEpoch}',
          bytes: bytes,
          displayName: r.name,
          assetId: r.assetId,
        ));
      } catch (_) {
        // 照片被删/无权限 → 跳过；若是 current 则顺延
        continue;
      }
    }
    if (photos.isEmpty) {
      await clearQueue();
      return null;
    }
    // current 失效（被跳过）时取第一张
    final ids = [for (final p in photos) p.assetId];
    if (currentAssetId == null || !ids.contains(currentAssetId)) {
      currentAssetId = photos.first.assetId;
    }

    // 模板按名字恢复（内置库）
    final templateName = sp.getString(_kTemplate);
    TemplateSelection? template;
    if (templateName != null && templateName.isNotEmpty) {
      try {
        final entries = await TemplateLibrary.loadAllBuiltIn();
        for (final e in entries) {
          if (e.name == templateName) {
            template = TemplateSelection(name: e.name, json: e.json);
            break;
          }
        }
      } catch (_) {
        template = null;
      }
    }
    return RestoredState(
      photos: photos,
      currentAssetId: currentAssetId,
      template: template,
    );
  }

  Future<void> clearQueue() async {
    final sp = await _sp;
    await sp.remove(_kPhotos);
    await sp.remove(_kCurrent);
  }
}
