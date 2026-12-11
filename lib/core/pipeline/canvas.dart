// 离屏画布工具：绘制回调 → ui.Image（处理器通用）。

import 'dart:ui' as ui;

Future<ui.Image> renderToImage(
  int width,
  int height,
  void Function(ui.Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final bounds = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final canvas = ui.Canvas(recorder, bounds);
  draw(canvas);
  return recorder.endRecording().toImage(width, height);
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
