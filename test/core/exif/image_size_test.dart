// 图像尺寸解析单测（JPEG SOF / PNG IHDR）。
// JPEG 用 7 张真实样片（存在性 guard：CI 无样片时跳过）+ 最小合成字节。

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/exif/image_size.dart';

void main() {
  test('JPEG 最小合成字节（SOF0）', () {
    // SOI + 假 APP1 段 + SOF0(高 2, 宽 3) + EOI
    final bytes = Uint8List.fromList([
      0xFF, 0xD8, //
      0xFF, 0xE1, 0x00, 0x04, 0x00, 0x00, // APP1 len=4
      0xFF, 0xC0, 0x00, 0x11, 0x08, 0x00, 0x02, 0x00, 0x03, 0x03, //
      0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
      0xFF, 0xD9,
    ]);
    expect(readJpegSofSize(bytes), const ImageSize(3, 2));
  });

  test('JPEG 渐进式（SOF2）同样支持', () {
    final bytes = Uint8List.fromList([
      0xFF, 0xD8, //
      0xFF, 0xC2, 0x00, 0x0B, 0x08, 0x01, 0xE0, 0x02, 0x80, 0x01, 0x22, 0x00,
    ]);
    expect(readJpegSofSize(bytes), const ImageSize(640, 480));
  });

  test('非 JPEG 返回 null', () {
    expect(readJpegSofSize(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isNull);
  });

  test('PNG IHDR 尺寸', () {
    final bytes = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG 签名
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, // IHDR len + type
      0x00, 0x00, 0x01, 0x00, // 宽 256
      0x00, 0x00, 0x00, 0x80, // 高 128
    ]);
    expect(readPngIhdrSize(bytes), const ImageSize(256, 128));
  });

  test('detectContainer：JPEG SOI', () {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
    expect(detectContainer(bytes), ImageContainer.jpeg);
  });

  test('detectContainer：PNG 签名', () {
    final bytes = Uint8List.fromList(
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    expect(detectContainer(bytes), ImageContainer.png);
  });

  test('detectContainer：HEIC brand（ftyp heic/heix/hevc/mif1/msf1）', () {
    Uint8List ftyp(String brand) => Uint8List.fromList([0x00, 0x00, 0x00, 0x18] + 'ftyp'.codeUnits + brand.codeUnits + [0x00, 0x00, 0x00, 0x00]);
    for (final brand in ['heic', 'heix', 'hevc', 'mif1', 'msf1']) {
      expect(detectContainer(ftyp(brand)), ImageContainer.heif, reason: brand);
    }
    // 大写 brand（个别厂商）也归 heif
    expect(detectContainer(ftyp('HEIC')), ImageContainer.heif);
  });

  test('detectContainer：ftyp 非 HEIF brand（mp4/isom）→ unknown', () {
    final bytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x18] + 'ftyp'.codeUnits + 'isom'.codeUnits + [0x00, 0x00, 0x00, 0x00]);
    expect(detectContainer(bytes), ImageContainer.unknown);
  });

  test('detectContainer：短字节/未知格式 → unknown', () {
    expect(detectContainer(Uint8List(0)), ImageContainer.unknown);
    expect(detectContainer(Uint8List.fromList([1, 2, 3])), ImageContainer.unknown);
    expect(detectContainer(Uint8List.fromList([0x00, 0x00, 0x00, 0x18, 0x00])),
        ImageContainer.unknown);
  });

  test('真实样片（7 品牌，S4 口径的尺寸兜底）', () {
    final dir = Directory('spike/fixtures/exif_samples');
    final jpgs = dir.listSync().whereType<File>().where((f) => f.path.toLowerCase().endsWith('.jpg')).toList();
    if (jpgs.isEmpty) {
      // ignore: avoid_print
      print('跳过：样片不在库中（见 spike/python/s4_fetch_samples.py）');
      return;
    }
    for (final f in jpgs) {
      final size = readJpegSofSize(f.readAsBytesSync());
      expect(size, isNotNull, reason: f.path);
      expect(size!.width, greaterThan(0));
      // ignore: avoid_print
      print('  ${f.uri.pathSegments.last} -> $size');
    }
  });
}
