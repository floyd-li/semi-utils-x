// HEIC EXIF 平台通道接口（02 §3 通道契约；实现属 W6）。
// Android：androidx.exifinterface（Kotlin，~100 行）；
// iOS/macOS：ImageIO（Swift，~100 行）。键名经 ExifNormalizer 语义归一后返回
// ——通道侧只做「原始 EXIF 键值 → exiftool 风格」的平移（Swift/Kotlin 侧
// 用各自 API 的字段名，由契约统一）。

/// 平台通道契约：读取 HEIC 文件的 EXIF 字段（exiftool 键名风格）。
abstract interface class ExifChannel {
  /// 返回归一化键（Make/Model/LensModel/...，见 core/exif/exif_tool_keys.dart）。
  /// 不支持 HEIC 或读取失败时抛 ExifError（通道侧转译为类型化错误）。
  Future<Map<String, String>> readHeicExif(String filePath);
}
