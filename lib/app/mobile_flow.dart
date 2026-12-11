// 移动三步流（04 §3：< 800px）：1 选片 → 2 编辑 → 3 导出。
// 平板竖屏沿用（网格 3 列，04 §7）。
// 注：wechat_assets_picker 内部依赖 flutter/material——本文件用 material
//（deprecation 告警行级忽略），与 material_ui 不混用。

import 'dart:async';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../../core/encode/encode_settings.dart';
import '../../core/storage/template_library.dart';
import '../../design_system/tokens.dart';
import '../../design_system/widgets.dart';
import 'export_state.dart';
import 'preview_controller.dart';
import 'state.dart';
import 'template_library_widget.dart';
import 'widgets/export_dialog.dart';
import 'widgets/photo_viewer.dart';

/// 移动子树根：自带 material 系 MaterialApp（wechat_assets_picker 与
/// material_ui 的 Localizations 类型不兼容——两库并存的隔离边界）。
class MobileFlow extends ConsumerStatefulWidget {
  const MobileFlow({super.key});

  @override
  ConsumerState<MobileFlow> createState() => _MobileFlowState();
}

class _MobileFlowState extends ConsumerState<MobileFlow> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(photoLibraryProvider);
    final template = ref.watch(templateSelectionProvider);
    // material 系子树（自带主题与本地化；与外壳的 material_ui 隔离）
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      home: Scaffold(
      appBar: AppBar(
        title: const Text('LensMark'),
        actions: [
          if (_step == 1 && photos.isNotEmpty && template != null)
            TextButton(
              onPressed: () => setState(() => _step = 2),
              child: const Text('下一步'),
            ),
        ],
      ),
      body: switch (_step) {
        0 => const _PickStep(),
        1 => const _EditStep(),
        _ => const _ExportStep(),
      },
        bottomNavigationBar: NavigationBar(
          selectedIndex: _step,
          onDestinationSelected: (i) => setState(() => _step = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.photo_library_outlined), label: '选片'),
            NavigationDestination(icon: Icon(Icons.tune), label: '编辑'),
            NavigationDestination(icon: Icon(Icons.ios_share), label: '导出'),
          ],
        ),
      ),
    );
  }
}

/// 步骤 1：相册多选（wechat_assets_picker → PhotoItem 队列）。
class _PickStep extends ConsumerWidget {
  const _PickStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photoLibraryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(QfSpacing.lg),
          child: FilledButton.icon(
            // 始终可用：队列非空时作为追加入口（W6 真机反馈）
            onPressed: () => _pick(context, ref),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(photos.isEmpty ? '从相册选择' : '继续添加照片'),
          ),
        ),
        Expanded(
          child: photos.isEmpty
              ? const EmptyState(
                  icon: Icons.photo_outlined,
                  message: '选择要加水印的照片',
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(QfSpacing.sm),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: QfSpacing.xs,
                    crossAxisSpacing: QfSpacing.xs,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, i) {
                    final photo = photos[i];
                    return Stack(
                      children: [
                        InkWell(
                          onTap: () => showPhotoViewer(
                            context,
                            initialIndex: i,
                            pages: [
                              for (final p in photos)
                                PhotoViewerPage(
                                  caption: p.displayName,
                                  child: Image(
                                      image: MemoryImage(p.bytes),
                                      fit: BoxFit.contain),
                                ),
                            ],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(QfRadius.sm),
                              image: DecorationImage(
                                image: MemoryImage(photo.bytes),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        // 单张删除入口（自由增删；误删可从相册重加）
                        Positioned(
                          top: 4,
                          right: 4,
                          child: InkWell(
                            onTap: () => _removePhoto(ref, photo),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close,
                                  size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// 删除单张；若删的是当前选中照片则顺延到剩余第一张。
  void _removePhoto(WidgetRef ref, PhotoItem photo) {
    final wasCurrent = ref.read(currentPhotoProvider) == photo.id;
    ref.read(photoLibraryProvider.notifier).remove(photo.id);
    if (wasCurrent) {
      final rest = ref.read(photoLibraryProvider);
      ref
          .read(currentPhotoProvider.notifier)
          .select(rest.isEmpty ? null : rest.first.id);
    }
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    // 已添加的照片预载为 picker 预选（勾选提示，防重复添加）
    final existingIds = <String>{};
    final preselected = <AssetEntity>[];
    for (final p in ref.read(photoLibraryProvider)) {
      final aid = p.assetId;
      if (aid == null || existingIds.contains(aid)) continue;
      existingIds.add(aid);
      final entity = await AssetEntity.fromId(aid);
      if (entity != null) preselected.add(entity);
    }
    if (!context.mounted) return;
    final assets = await AssetPicker.pickAssets(
      context,
      pickerConfig: AssetPickerConfig(
        maxAssets: 100,
        requestType: RequestType.image,
        selectedAssets: preselected,
      ),
    );
    if (assets == null || assets.isEmpty) return;
    final items = <PhotoItem>[];
    for (final asset in assets) {
      // 勾选提示语义：已在队列的不重复添加（取消勾选不删除——删除走队列按钮）
      if (existingIds.contains(asset.id)) continue;
      Uint8List? bytes;
      try {
        bytes = await asset.originBytes;
      } catch (_) {
        bytes = null;
      }
      bytes ??= (await asset.thumbnailDataWithSize(
              const ThumbnailSize(2000, 2000)))
          ?.buffer
          .asUint8List();
      if (bytes == null) continue;
      items.add(PhotoItem(
        id: 'asset_${asset.id}_${DateTime.now().microsecondsSinceEpoch}',
        bytes: bytes,
        displayName: asset.title ?? 'photo_${asset.id}',
        assetId: asset.id,
      ));
    }
    if (items.isNotEmpty) {
      ref.read(photoLibraryProvider.notifier).addAll(items);
      ref.read(currentPhotoProvider.notifier).select(items.first.id);
      // 选片完成即默认选中模板（选片→导出直通路径也有模板可用）
      await ensureTemplateSelected(ref);
    }
  }
}

/// 默认选中第一个内置模板（零配置出图）。幂等：已有选中则跳过。
Future<void> ensureTemplateSelected(WidgetRef ref) async {
  if (ref.read(templateSelectionProvider) != null) return;
  final entries = await ref.read(builtInTemplatesProvider.future);
  if (entries.isEmpty) return;
  if (ref.read(templateSelectionProvider) != null) return;
  ref.read(templateSelectionProvider.notifier).select(
        TemplateSelection(name: entries.first.name, json: entries.first.json),
      );
}

/// 步骤 2：真渲染预览（120ms 防抖 → RenderEngine）+ 模板选择。
class _EditStep extends ConsumerStatefulWidget {
  const _EditStep();

  @override
  ConsumerState<_EditStep> createState() => _EditStepState();
}

class _EditStepState extends ConsumerState<_EditStep> {
  @override
  void initState() {
    super.initState();
    // 进入编辑步骤：默认选中第一个内置模板（零配置出图；选中触发 provider
    // listen → renderNow 调度）。无默认选中时 renderNow 会因 template==null
    // 空态返回，而空态满足 loading 语义 → UI 永远转圈（真机实测 bug）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ensureTemplateSelected(ref);
      unawaited(ref.read(previewRenderProvider.notifier).renderNow());
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photos = ref.watch(photoLibraryProvider);
    final currentId = ref.watch(currentPhotoProvider);
    final photo = photos.where((p) => p.id == currentId).firstOrNull;
    final template = ref.watch(templateSelectionProvider);
    final preview = ref.watch(previewRenderProvider);

    return Column(
      children: [
        Expanded(
          child: photo == null
              ? const EmptyState(icon: Icons.image_outlined, message: '先回到选片')
              : template == null
                  ? const EmptyState(
                      icon: Icons.style_outlined, message: '在下方选择模板')
                  : preview.error != null
                      ? _PreviewError(error: preview.error!)
                      : preview.image != null
                          ? GestureDetector(
                              // 点击图片 → 全屏查看渲染结果（缩放/平移仍在内层）
                              onTap: () {
                                final image = preview.image;
                                if (image == null) return;
                                unawaited(showPhotoViewer(
                                  context,
                                  pages: [
                                    PhotoViewerPage(
                                      caption:
                                          '${photo.displayName} · 渲染结果',
                                      child: RawImage(
                                          image: image, fit: BoxFit.contain),
                                    ),
                                  ],
                                ));
                              },
                              child: InteractiveViewer(
                                maxScale: 8,
                                child: Center(
                                  child: RawImage(
                                      image: preview.image,
                                      fit: BoxFit.contain),
                                ),
                              ),
                            )
                          : const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 12),
                                  Text('渲染中…'),
                                ],
                              ),
                            ),
        ),
        SizedBox(
          height: 180,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: QfSpacing.lg, vertical: QfSpacing.sm),
                child: Text(
                  '选择模板',
                  style: TextStyle(
                    fontSize: QfTypography.labelSize,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
              const Expanded(child: TemplateLibraryWidget()),
            ],
          ),
        ),
      ],
    );
  }
}

/// 步骤 3：导出（对话框复用桌面实现；保存相册/分享随 W6 真机接线）。
class _ExportStep extends ConsumerWidget {
  const _ExportStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(exportSettingsProvider).settings;
    final photos = ref.watch(photoLibraryProvider);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 图片质量（JPEG；0-100，导出前可调）
          SizedBox(
            width: 280,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  settings.format == OutputFormat.jpeg
                      ? '图片质量（${settings.quality}）'
                      : '格式：PNG（无损，无质量选项）',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: QfTypography.captionSize,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                if (settings.format == OutputFormat.jpeg)
                  Slider(
                    value: settings.quality.clamp(0, 100).toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 100,
                    label: '${settings.quality}',
                    onChanged: (v) => ref
                        .read(exportSettingsProvider.notifier)
                        .setQuality(v.round()),
                  ),
                const SizedBox(height: QfSpacing.xs),
                // 格式切换（轻量 SegmentedControl）
                SegmentedButton<OutputFormat>(
                  segments: const [
                    ButtonSegment(
                        value: OutputFormat.jpeg,
                        label: Text('JPEG', style: TextStyle(fontSize: 12))),
                    ButtonSegment(
                        value: OutputFormat.png,
                        label: Text('PNG', style: TextStyle(fontSize: 12))),
                  ],
                  selected: {settings.format},
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onSelectionChanged: (s) => ref
                      .read(exportSettingsProvider.notifier)
                      .setFormat(s.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: QfSpacing.lg),
          FilledButton.icon(
            onPressed: photos.isEmpty
                ? null
                : () => showExportDialog(context, ref),
            icon: const Icon(Icons.ios_share),
            label: Text(
                photos.isEmpty ? '先回选片添加照片' : '开始导出（${photos.length} 张）'),
          ),
          const SizedBox(height: QfSpacing.md),
          Text(
            '导出后保存到相册 / 分享',
            style: TextStyle(
              fontSize: QfTypography.captionSize,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}


/// 预览渲染错误（02 §11：错误卡 + 指引）。
class _PreviewError extends StatelessWidget {
  const _PreviewError({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.error),
        ),
        child: SingleChildScrollView(
          child: Text(
            error,
            style: TextStyle(fontSize: 12, color: scheme.error),
          ),
        ),
      ),
    );
  }
}
