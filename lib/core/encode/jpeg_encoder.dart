// JPEG 编码：Isolate 内 package:image（S2 验证路径：12MP q90/4:2:0
// AOT 523ms；Isolate.run 不阻塞 UI isolate——02 §3.3 渲染串行的补偿）。

import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'encode_settings.dart';

class JpegEncoder {
  const JpegEncoder();

  /// 编码一张已渲染的图像（rawRgba 在 Isolate 间转移，无拷贝）。
  Future<Uint8List> encode(ui.Image image, EncodeSettings settings) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) {
      throw StateError('无法读取图像像素（toByteData rawRgba 失败）');
    }
    final rgba = byteData.buffer
        .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
    // 闭包仅捕获纯值（ui.Image 不可跨 isolate 发送）
    final width = image.width;
    final height = image.height;
    final quality = settings.quality;
    final chroma420 = settings.chroma420;
    return Isolate.run(
        () => _encodeBytes(rgba, width, height, quality, chroma420));
  }
}

/// Isolate 入口：rawRgba → JPEG（4:2:0 与 q90 为 S2 校准默认）。
Uint8List _encodeBytes(
  Uint8List rgba,
  int width,
  int height,
  int quality,
  bool chroma420,
) {
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    numChannels: 4,
  );
  return img.encodeJpg(
    image,
    quality: quality,
    chroma: chroma420 ? img.JpegChroma.yuv420 : img.JpegChroma.yuv444,
  );
}
