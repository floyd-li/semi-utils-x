// FocalLengthIn35mmFormat 计算兜底（03 §3.4）。
// 0xA405 缺失时：等效焦距 = FocalLength × 36mm / 传感器宽(mm)。
// 传感器宽 = 像素宽 / FocalPlaneXResolution × mmPerUnit。

/// 由 FocalPlane 分辨率推算 35mm 等效焦距；输入不足返回 null。
/// 注意：真实样片普遍携带 0xA405，此路径暂无真实样本验证（合成数据单测覆盖公式）。
double? computeFocalLength35mm({
  required double? focalLength,
  required double? focalPlaneXResolution,
  required int? focalPlaneResolutionUnit,
  required int? pixelWidth,
}) {
  if (focalLength == null ||
      focalPlaneXResolution == null ||
      focalPlaneXResolution <= 0 ||
      pixelWidth == null ||
      pixelWidth <= 0) {
    return null;
  }
  // ResolutionUnit：2 = 英寸、3 = 厘米；缺省/1 按 EXIF 惯例视为英寸
  final mmPerUnit = switch (focalPlaneResolutionUnit) {
    3 => 10.0,
    _ => 25.4,
  };
  final sensorWidthMm = pixelWidth / focalPlaneXResolution * mmPerUnit;
  if (sensorWidthMm <= 0) return null;
  return focalLength * 36.0 / sensorWidthMm;
}
