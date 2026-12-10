# 05 · 平台适配方案

> 对应决策记录：[`adr/ADR-004-heic-exif-platform.md`](adr/ADR-004-heic-exif-platform.md)

## 1. 五端能力矩阵

| 能力 | Windows | Linux | macOS | Android | iOS | 实现机制 |
| --- | --- | --- | --- | --- | --- | --- |
| 选择文件 / 文件夹 | ✅ | ✅ | ✅ | — | — | `file_selector` |
| 拖放文件 / 文件夹 | ✅ | ✅ | ✅ | — | — | `desktop_drop`（Wayland 需 Spike 验证） |
| 相册多选 | — | — | — | ✅ | ✅ | `wechat_assets_picker`（系统选择器路径优先） |
| 读取 JPEG/PNG EXIF | ✅ 纯 Dart | ✅ | ✅ | ✅ | ✅ | `core/exif` |
| 读取 HEIC EXIF | P1（WIC） | P1（libheif） | ✅ ImageIO | ✅ `ExifInterface` | ✅ ImageIO | 平台通道 `exif_channel` |
| 解码 HEIC | 🟡 尽力解码（S3 实测 Win11 26H2 可解，视系统 HEVC；失败降级提示） | ❌ v1（待验证） | ✅ Flutter 平台解码 | ✅ `ImageDecoder`（S3 实测 API 37 通过） | ✅ | Flutter 内置 / `heic_channel` 兜底；Windows 证据来自 flutter_tester，S1 后用桌面 app 复核 |
| JPEG 编码 | ✅ `package:image`（Isolate） | ✅ | ✅ | ✅ | ✅ | `core/encode`；超预算则原生通道 |
| PNG 编码 | ✅ dart:ui | ✅ | ✅ | ✅ | ✅ | `toByteData(png)` |
| 写入目录 | ✅ | ✅ | ✅ | 限应用目录 | 限应用沙盒 | `OutputSink.directory` |
| 保存到系统相册 | — | — | — | ✅ | ✅ | `gal` |
| 系统分享 | — | — | ✅（P1） | ✅ | ✅ | `share_plus` |
| 打开输出位置 | ✅ | ✅ | ✅ | — | — | `url_launcher`(file) / 平台通道 |
| 后台处理 | ✅ | ✅ | ✅ | P2 | P2 | v1 前台 + 中断恢复 |
| 文件关联（.json 打开） | ✅ | ✅ | ✅ | ✅（Intent） | ✅（UTI） | `go_router` 深链 + 平台声明 |

## 2. 平台通道清单（原生代码面）

| 平台 | 语言 | 通道 | 方法 | 约行数 | 用途 |
| --- | --- | --- | --- | --- | --- |
| Android | Kotlin | `lensmark/exif` | `readExif(path): Map<String,String>` | ~100 | HEIC/HEIF 与 JPEG 兜底（`androidx.exifinterface`）；含 `FocalLengthIn35mmFilm`、方向 |
| Android | Kotlin | `lensmark/heic`（按需） | `decode(path, maxEdge): ByteArray(JPEG)` | ~80 | 当 Flutter 解码失败时的兜底（`ImageDecoder` + `Bitmap.compress`） |
| iOS / macOS | Swift | `lensmark/exif` | `readExif(path): Map<String,String>` | ~120 | `CGImageSourceCopyPropertiesAtIndex` → 扁平化（Exif / TIFF / GPS 字典） |
| Windows（P1） | C++ | `lensmark/heic` | `decode(path): ByteArray` | ~150 | WIC + HEIF 扩展（需系统已安装「HEIF 图像扩展」） |
| Linux（P1） | Dart FFI | `lensmark/heic` | — | ~100 | `libheif` 动态加载，缺失时降级提示 |

原则：通道只做"取数据/调系统能力"，不含业务逻辑；每个通道方法有 JSON 契约测试（`integration_test`）。

## 3. EXIF 字段归一化（exiftool 键名）

| exiftool 键 | JPEG（TIFF/EXIF 标签） | Android `ExifInterface` | Apple `ImageIO` 键 | 备注 |
| --- | --- | --- | --- | --- |
| `Make` | 0x010F | `TAG_MAKE` | `{TIFF}.Make` | 保留原始大小写，匹配 Logo 时小写 |
| `Model` | 0x0110 | `TAG_MODEL` | `{TIFF}.Model` | — |
| `CameraModelName` | — | — | — | 本产品：等于 `Model`，并做与 exiftool 一致的常见清理（去厂商前缀、`_`→空格由模板 `replace` 处理） |
| `LensModel` | 0xA434 | `TAG_LENS_MODEL` | `{Exif}.LensModel` | 无则 `LensID`/MakerNote（v1 不解析 MakerNote） |
| `FocalLength` | 0x920A | `TAG_FOCAL_LENGTH` | `{Exif}.FocalLength` | 分数 → 小数 |
| `FocalLengthIn35mmFormat` | 0xA405 | `TAG_FOCAL_LENGTH_IN_35MM_FILM` | `{Exif}.FocalIn35mmFilm` | 缺失时计算（03 §3.4） |
| `FNumber` / `AperatureValue` | 0x829D / 0x9202 | `TAG_F_NUMBER` / `TAG_APERTURE_VALUE` | `{Exif}.FNumber` / `.ApertureValue` | 渲染为 `N.N`；原版模板拼 `f/{{…}}` |
| `ShutterSpeed` | 0x9201（APEX） | `TAG_EXPOSURE_TIME` | `{Exif}.ExposureTime` | 转为 `1/N`（N≥1 取整）或 `N s` |
| `ISO` | 0x8827 / 0x14Exxxx | `TAG_ISO_SPEED_RATINGS` / `TAG_PHOTOGRAPHIC_SENSITIVITY` | `{Exif}.ISOSpeedRatings[0]` | — |
| `DateTimeOriginal` | 0x9003 | `TAG_DATETIME_ORIGINAL` | `{Exif}.DateTimeOriginal` | 统一 `YYYY:MM:DD HH:MM:SS` |
| `ImageWidth` / `ImageHeight` | 0xA002 / 0xA003 | `TAG_PIXEL_X_DIMENSION` / `TAG_PIXEL_Y_DIMENSION` | `{Exif}.PixelXDimension` / `.PixelYDimension` | **原始尺寸**（不含方向） |
| `Orientation` | 0x0112 | `TAG_ORIENTATION` | `{TIFF}.Orientation` | 加载时旋转 |

字段归一化实现于 `core/exif/ExifNormalizer`，单输入单输出，便于表格驱动测试。

## 4. 文件、相册与输出

### 4.1 桌面

- 输入：`file_selector` 选文件/文件夹；递归扫描（深度 ≤ 20，与原版一致）；后缀 `.jpg .jpeg .png .heic .heif`（HEIC 在 Windows 尝试解码、失败才提示转 JPEG（S3 实测多数 Win11 可解）；Linux v1 不支持直接提示）。
- 输出目录：默认 `~/Pictures/<AppName>/`，可记忆上次；「打开输出位置」。
- 命名：`{stem}{suffix}.jpg`（默认 `_wm`）；冲突策略三选一。
- 临时文件：写入 `<输出目录>/.<name>.part` → 完成后改名，避免半成品。

### 4.2 移动

- 选取：`wechat_assets_picker`（Android 13+ 系统 Photo Picker 免权限；iOS PHPicker 免相册权限）→ 通过 `AssetEntity.originalFile` 取原字节（保留 EXIF）。
- 保存：`gal` 保存到相册（Android 10+ 分区存储无需权限；iOS 需 `NSPhotoLibraryAddUsageDescription`）。相册名默认应用名。
- 分享：导出到 `<cache>/export/<jobId>/` → `share_plus.shareMultiple`（移动端唯一可能联网的路径，由系统面板决定）。
- 文件提供：iOS `UIFileSharingEnabled` 可选（便于 Finder 取出）。

## 5. 生命周期与后台

| 场景 | 处理 |
| --- | --- |
| 移动切后台 | 顶部横幅提示；iOS 允许短暂完成当前项（`beginBackgroundTask` ~30s 预留，P1） |
| 系统终止 | 任务状态持久化（`<appSupport>/jobs/<id>.json`：已完成项、剩余项）；下次启动提示「继续上次任务？」 |
| 来电 / 切应用 | 渲染阶段不可中断（单项内），编码前后检查点可暂停 |
| 桌面关窗 | 运行中确认；确认后取消并保存已完成结果 |
| 多窗口（桌面） | v1 单窗口 |

## 6. 性能与内存

| 项 | 策略 |
| --- | --- |
| 解码上限 | 预览 ≤ 2048px；导出 ≤ 用户「最大边长」（默认 8192，可原图）；> 100MP 提示缩放 |
| 全分辨率持有 | 任一时刻 ≤ 1 张；用完 `dispose()` |
| 预览缓存 | LRU 8 张 `ui.Image`，按 (photoId, templateHash, scale) 键 |
| 缩略图 | 磁盘缓存 500MB 上限，解码宽 256 |
| 编码 | `Isolate.run`；JPEG 质量按设置；PNG 仅无损需求 |
| 启动 | 预加载内置字体与模板索引 < 300ms；延迟加载 Logo |
| 低内存设备 | 检测 `didHaveMemoryPressure` → 清空预览缓存 |

## 7. 安全与权限声明

| 平台 | 权限 | 说明 |
| --- | --- | --- |
| Android | `READ_MEDIA_IMAGES`（仅 API < 33 回退路径，若启用） | v1 优先系统 Photo Picker；`minSdk 26` |
| iOS | `NSPhotoLibraryAddUsageDescription` | 仅保存相册；读取经 PHPicker 无需权限 |
| 桌面 | 无 | 文件访问经系统选择器；Linux 遵循 XDG 目录 |

无 `INTERNET` 权限（Android manifest 显式不声明；iOS/macOS 沙盒默认无网络，启用 App Sandbox）。`share_plus` 在 iOS 调起系统分享不需网络权限。

## 8. 打包与分发

| 平台 | 产物 | 工具 | 签名 / 公证 | 最低系统 |
| --- | --- | --- | --- | --- |
| Windows | `.msix`（Store 就绪）+ 便携 `.zip` | `msix` 包 / `flutter build windows` | Authenticode（可选） | Windows 10 1809+ |
| macOS | `.dmg` | `create_dmg` / `flutter_distributor` | Developer ID 签名 + 公证 | macOS 11+ |
| Linux | AppImage + `.deb` | `flutter_distributor` | 无 | Ubuntu 20.04+ / Debian 11+（GTK3） |
| Android | `.apk`（GitHub Release）+ `.aab` | `flutter build apk/appbundle` | 上传密钥 | Android 8.0（API 26） |
| iOS | `.ipa` → TestFlight / App Store | Xcode / `flutter build ipa` | Apple 开发者账号（Q5 已拍板：TestFlight 为主路径；无账号期间提供源码构建文档） | iOS 14+ |

- 版本：语义化 `MAJOR.MINOR.PATCH+BUILD`；`pubspec.yaml` 单一来源。
- 更新：v1 不做应用内更新（桌面提示去 Release 页；移动走商店/站点）。
- CI：GitHub Actions 矩阵（ubuntu / windows / macos 构建 + 单测 + Golden；android 构建；ios 构建需 macOS runner，签名后置）。

## 9. 国际化

- v1：简体中文 `zh`、英文 `en`（ARB，`gen_l10n`）；日期/数字经 `intl`。
- 模板显示名双语；用户自定义名称不翻译。
- 右对左语言不在 v1 范围（布局用 `Directionality` 预留）。

## 10. 平台专项风险

| 风险 | 平台 | 缓解 |
| --- | --- | --- |
| Wayland 拖放失效 | Linux | Spike 验证；备选 GTK 文件选择器拖入 |
| 低端 Android HEVC 解码缺失 | Android | `heic_channel` 兜底 + 明确错误提示 |
| iOS 后台挂起 | iOS | 前台策略 + 持久化续做 |
| Windows HEIF 扩展未安装 | Windows | P1 实现时检测并引导安装 |
| 字体渲染差异（DirectWrite / CoreText / FreeType） | 桌面 | 本产品使用自带 Skia 文本栈，差异可控；Golden 分平台基线 |
