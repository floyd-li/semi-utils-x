// FocalLengthIn35mm 计算兜底单测（03 §3.4 公式，合成数据）。

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/exif/focal_35mm.dart';

void main() {
  test('全幅传感器（36mm）等效焦距 = 实际焦距', () {
    // 6000px / 3.6cm → XRes = 1666.67 px/cm（unit=3）
    final v = computeFocalLength35mm(
      focalLength: 50,
      focalPlaneXResolution: 16667 / 10,
      focalPlaneResolutionUnit: 3,
      pixelWidth: 6000,
    );
    expect(v, closeTo(50, 0.01));
  });

  test('APS-C（约 23.6mm）×1.5x 等效系数', () {
    // 4000px / 2.36cm → XRes ≈ 1694.9 px/cm
    final v = computeFocalLength35mm(
      focalLength: 35,
      focalPlaneXResolution: 1694.9,
      focalPlaneResolutionUnit: 3,
      pixelWidth: 4000,
    );
    expect(v, closeTo(35 * 36 / 23.6, 0.1));
  });

  test('英寸单位（unit=2）', () {
    // 传感器 36mm = 1.4173 英寸；6000px → XRes ≈ 4233.3 px/inch
    final v = computeFocalLength35mm(
      focalLength: 24,
      focalPlaneXResolution: 4233.3,
      focalPlaneResolutionUnit: 2,
      pixelWidth: 6000,
    );
    expect(v, closeTo(24, 0.05));
  });

  test('输入不足返回 null', () {
    expect(
      computeFocalLength35mm(
        focalLength: null,
        focalPlaneXResolution: 300,
        focalPlaneResolutionUnit: 2,
        pixelWidth: 6000,
      ),
      isNull,
    );
    expect(
      computeFocalLength35mm(
        focalLength: 50,
        focalPlaneXResolution: 0,
        focalPlaneResolutionUnit: 2,
        pixelWidth: 6000,
      ),
      isNull,
    );
  });
}
