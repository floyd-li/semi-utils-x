// exiftool 键名映射表（S4 定稿：4 处命名差异 + 三星 0x0100 写法 + Thumbnail 隔离）。
// 左侧 = exiftool 键（模板/归一化输出），右侧 = package:exif 键候选（按序回退）。

/// package:exif 把 IFD1（缩略图）键加 `Thumbnail ` 前缀，天然与主图隔离。
const Map<String, List<String>> exifKeyMap = {
  'Make': ['Image Make'],
  'Model': ['Image Model'],
  'LensMake': ['EXIF LensMake'],
  'LensModel': ['EXIF LensModel'],
  'FocalLength': ['EXIF FocalLength'],
  // exiftool: FocalLengthIn35mmFormat；EXIF 规范/package:exif: ...Film
  'FocalLengthIn35mmFormat': ['EXIF FocalLengthIn35mmFilm'],
  'FNumber': ['EXIF FNumber'],
  'ApertureValue': ['EXIF ApertureValue'],
  'ExposureTime': ['EXIF ExposureTime'],
  // exiftool: ShutterSpeed = ShutterSpeedValue 的 PrintConv
  'ShutterSpeed': ['EXIF ShutterSpeedValue'],
  'ISO': ['EXIF ISOSpeedRatings', 'EXIF PhotographicSensitivity'],
  'DateTimeOriginal': ['EXIF DateTimeOriginal'],
  // exiftool: CreateDate；EXIF 规范/package:exif: DateTimeDigitized
  'CreateDate': ['EXIF DateTimeDigitized'],
  'ModifyDate': ['Image DateTime'],
  // 尺寸：IFD0 0x0100 → ExifIFD 0x0100（三星）→ ExifIFD 0xA002（多数）
  'ImageWidth': ['Image ImageWidth', 'EXIF ImageWidth', 'EXIF ExifImageWidth'],
  'ImageHeight': [
    'Image ImageLength',
    'EXIF ImageLength',
    'EXIF ExifImageLength',
  ],
  'Orientation': ['Image Orientation'],
  // FocalLengthIn35mm 计算兜底所需的传感器参数（03 §3.4）
  'FocalPlaneXResolution': ['EXIF FocalPlaneXResolution'],
  'FocalPlaneResolutionUnit': ['EXIF FocalPlaneResolutionUnit'],
};

/// 归一化输出键（模板可引用的 exiftool 风格集合；CameraModelName = Model，
/// 纯 Dart 侧无平台友好名，03 §3.4）。
const Set<String> normalizedKeys = {
  'Make', 'Model', 'CameraModelName', 'LensMake', 'LensModel',
  'FocalLength', 'FocalLengthIn35mmFormat', 'FNumber', 'ApertureValue',
  'ExposureTime', 'ShutterSpeed', 'ISO', 'DateTimeOriginal', 'CreateDate',
  'ModifyDate', 'ImageWidth', 'ImageHeight', 'Orientation',
};
