// PNG 编码：dart:ui 原生路径（02 §4.2：toByteData(png) 原生速度）。

import 'dart:typed_data';
import 'dart:ui' as ui;

class PngEncoder {
  const PngEncoder();

  Future<Uint8List> encode(ui.Image image) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('无法编码 PNG（toByteData png 失败）');
    }
    return byteData.buffer
        .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
  }
}
