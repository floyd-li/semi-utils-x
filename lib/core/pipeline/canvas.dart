// 离屏画布工具：绘制回调 → ui.Image（处理器通用）。

import 'dart:async';

import 'dart:ui' as ui;

/// 单帧渲染超时（大图 + GPU 驱动挂死保护；W6 真机实测必要性）。
const Duration _renderTimeout = Duration(seconds: 30);

Future<ui.Image> renderToImage(
  int width,
  int height,
  void Function(ui.Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final bounds = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final canvas = ui.Canvas(recorder, bounds);
  draw(canvas);
  final picture = recorder.endRecording();
  return picture.toImage(width, height).timeout(_renderTimeout, onTimeout: () {
    throw TimeoutException('Picture.toImage 超时（${width}x$height，>30s）',
        _renderTimeout);
  });
}

/// 以指定尺寸重绘一张图（FilterQuality.high；resize/crop 用）。
Future<ui.Image> redrawImage(
  ui.Image src,
  int width,
  int height,
) async {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('非法尺寸 ${width}x$height');
  }
  return renderToImage(width, height, (canvas) {
    final dst = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final paint = ui.Paint()
      ..filterQuality = ui.FilterQuality.high
      ..isAntiAlias = true;
    canvas.drawImageRect(src, ui.Rect.fromLTWH(0, 0,
        src.width.toDouble(), src.height.toDouble()), dst, paint);
  });
}
