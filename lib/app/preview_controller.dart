// 预览渲染控制器：模板/照片变化 → 120ms 防抖 → RenderEngine → ui.Image 状态。

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/render/render_engine.dart';
import 'export_controller.dart';
import 'state.dart';

/// 预览渲染结果（加载/数据/错误三态）。
class PreviewState {
  const PreviewState({this.image, this.error});

  final ui.Image? image;
  final String? error;

  bool get loading => image == null && error == null;
}

final previewRenderProvider =
    NotifierProvider<PreviewRenderNotifier, PreviewState>(
        PreviewRenderNotifier.new);

class PreviewRenderNotifier extends Notifier<PreviewState> {
  Timer? _debounce;
  int _generation = 0;

  @override
  PreviewState build() {
    ref.listen(photoLibraryProvider, (_, _) => _schedule());
    ref.listen(currentPhotoProvider, (_, _) => _schedule());
    ref.listen(templateSelectionProvider, (_, _) => _schedule());
    return const PreviewState();
  }

  /// 模板/照片变化 → 120ms 防抖（04 §6）。
  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), renderNow);
  }

  /// 立即渲染（手动触发口）。
  Future<void> renderNow() async {
    final gen = ++_generation;
    final photos = ref.read(photoLibraryProvider);
    final currentId = ref.read(currentPhotoProvider);
    final template = ref.read(templateSelectionProvider);
    final photo =
        photos.where((p) => p.id == currentId).firstOrNull;

    if (photo == null || template == null) {
      debugPrint('preview|photo==${photo == null ? "null" : "ok"} template==${template == null ? "null" : "ok"} → 空态');
      state = const PreviewState();
      return;
    }

    debugPrint('preview|ensureReady 开始');
    await SharedRender.instance.ensureReady();
    debugPrint('preview|ensureReady 完成');
    if (gen != _generation) return;

    try {
      final image = await SharedRender.instance.engine.render(RenderInput(
        bytes: photo.bytes,
        templateJson: template.json,
        fonts: SharedRender.instance.fonts,
        filePath: photo.filePath,
        maxEdge: 2048, // 预览解码级限边（配合 scale；导出=设置值）
        scale: 0.5, // 预览减半（导出 scale=1，02 §4.3）
      ));
      if (gen != _generation) {
        image.dispose();
        return;
      }
      state = PreviewState(image: image);
    } catch (e) {
      if (gen != _generation) return;
      state = PreviewState(error: '$e');
    }
  }
}

/// rawRgba 提取（UI ImageProvider 用）。
Future<Uint8List> imageToRgba(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) throw StateError('toByteData 失败');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
