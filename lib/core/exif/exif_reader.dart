// ExifReader：JPEG/PNG 字节 → 归一化 EXIF（exiftool 键名风格）。
// 编排：package:exif 原始标签 → 键映射（exif_tool_keys）→ PrintConv 格式化
// （exif_normalizer）→ 尺寸 SOF/IHDR 兜底 → FocalLength35mm 计算兜底。
// HEIC 的 EXIF 读取走 platform/exif_channel.dart（Android/iOS/macOS）。

import 'dart:typed_data';

import 'package:exif/exif.dart';

import 'exif_normalizer.dart';
import 'focal_35mm.dart';
import 'image_size.dart';

class ExifReader {
  const ExifReader();

  /// 读取 JPEG 的 EXIF 并归一化（键名/格式与原版 semi-utils 的
  /// exiftool 输出对齐——模板可直接引用）。
  Future<Map<String, String>> readJpeg(Uint8List bytes) async {
    final tags = await readExifFromBytes(bytes);
    return _normalize(tags, bytes);
  }

  /// 读取 PNG（EXIF 块若存在走同一解析；尺寸走 IHDR）。
  Future<Map<String, String>> readPng(Uint8List bytes) async {
    final tags = await readExifFromBytes(bytes);
    return _normalize(tags, bytes);
  }

  Map<String, String> _normalize(Map<String, IfdTag> tags, Uint8List bytes) {
    final sof = readJpegSofSize(bytes) ?? readPngIhdrSize(bytes);
    final out = normalizeExif(
      (key) => tags[key]?.printable,
      sofWidth: sof?.width,
      sofHeight: sof?.height,
    );

    // FocalLengthIn35mmFormat 缺失 → FocalPlane 计算兜底
    if (!out.containsKey('FocalLengthIn35mmFormat')) {
      final focal = _rational(out['FocalLength']);
      final fpx = _rational(_raw(tags, 'EXIF FocalPlaneXResolution'));
      final unit = int.tryParse(
          _raw(tags, 'EXIF FocalPlaneResolutionUnit') ?? '');
      final pixelWidth = int.tryParse(out['ImageWidth'] ?? '');
      final computed = computeFocalLength35mm(
        focalLength: focal,
        focalPlaneXResolution: fpx,
        focalPlaneResolutionUnit: unit,
        pixelWidth: pixelWidth,
      );
      if (computed != null) {
        out['FocalLengthIn35mmFormat'] =
            computed.round().toString();
      }
    }
    return out;
  }
}

String? _raw(Map<String, IfdTag> tags, String key) =>
    tags[key]?.printable.trim();

double? _rational(String? s) {
  if (s == null) return null;
  s = s.replaceAll(' mm', '').trim();
  final slash = s.indexOf('/');
  if (slash < 0) return double.tryParse(s);
  final n = double.tryParse(s.substring(0, slash));
  final d = double.tryParse(s.substring(slash + 1));
  if (n == null || d == null || d == 0) return null;
  return n / d;
}
