// 图像尺寸解析（JPEG SOF / PNG IHDR）——纯字节输入，无 IO。
// S4 定稿：iPhone/富士/DJI 无 EXIF 尺寸标签，exiftool 的 ImageWidth
// 从 JPEG 位流（[File] 组）解析；本文件复刻该语义，作为尺寸兜底。

import 'dart:typed_data';

class ImageSize {
  const ImageSize(this.width, this.height);

  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is ImageSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => '${width}x$height';
}

/// JPEG SOF0/1/2 的尺寸（跳过 EXIF/量化表等 segment）。
ImageSize? readJpegSofSize(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final marker = bytes[i + 1];
    if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD9)) {
      i += 2;
      continue;
    }
    final len = (bytes[i + 2] << 8) | bytes[i + 3];
    if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
      if (i + 9 < bytes.length) {
        final h = (bytes[i + 5] << 8) | bytes[i + 6];
        final w = (bytes[i + 7] << 8) | bytes[i + 8];
        return ImageSize(w, h);
      }
      return null;
    }
    i += 2 + len;
  }
  return null;
}

/// PNG IHDR 的尺寸（固定偏移 16/20）。
ImageSize? readPngIhdrSize(Uint8List bytes) {
  const pngHeader = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (bytes.length < 24) return null;
  for (var i = 0; i < pngHeader.length; i++) {
    if (bytes[i] != pngHeader[i]) return null;
  }
  final w = _be32(bytes, 16);
  final h = _be32(bytes, 20);
  return ImageSize(w, h);
}

int _be32(Uint8List b, int offset) =>
    (b[offset] << 24) | (b[offset + 1] << 16) | (b[offset + 2] << 8) |
    b[offset + 3];
