# ADR-004 · EXIF / HEIC 平台策略：纯 Dart 解析 JPEG/PNG，HEIC 走平台通道；Win/Linux HEIC 延后至 v1.1

- **日期**：2026-12-10 · **状态**：已决策（S3 部分回填 + S4 已回填：Android 解码通过、Windows 语义修正；iOS/26/Linux 待）· **关联**：`05-platform-adaptation.md`

## 决策点

替换 GPL 的 exiftool 后，如何在五端读取 EXIF 并解码 HEIC（iPhone 默认格式），同时不引入 libheif 五端交叉编译？

## 候选方案

A. 分层：JPEG/PNG 用纯 Dart 解析；HEIC 的 EXIF 与解码经**平台通道**（Android `ExifInterface`/`ImageDecoder`，Apple `ImageIO`）；Win/Linux 的 HEIC 延后（WIC / libheif FFI） · B. 全平台 FFI 绑定 libheif + libde265（自编译五端） · C. 不支持 HEIC（提示用户转换）· D. 依赖现有第三方 HEIC Flutter 插件

## 选择：A

## 选择理由

- 覆盖 HEIC 的**主要来源**（iPhone / 新款 Android / macOS 相机导入）在 v1 即可用，且通道代码 ≈ 100–200 行/平台。
- JPEG 是桌面相机用户的主路径，纯 Dart 即可，零原生依赖。
- 不把 libheif 的交叉编译（Android NDK、iOS、三桌面）引入 v1 关键路径，符合 C6（LLM 编码）与构建复杂度约束。
- 许可干净：`androidx.exifinterface`（Apache-2.0）、ImageIO（系统）、纯 Dart（MIT）。

## 反选论证

- **B. libheif 全平台**：五端交叉编译与随包分发（GPL 的 libde265 需替换为 dav1d/aom 等以避 GPL）使构建链复杂度倍增；v1 不应为此付出成本。
- **C. 完全不支持 HEIC**：iPhone 用户是核心受众之一，v1 不支持会直接失去该群体。
- **D. 第三方插件**：pub.dev 上 HEIC 相关插件多为 libheif 绑定或维护不活跃，且桌面支持参差；与 B 同病。

## 接受的代价

- **Windows/Linux v1 不支持 HEIC**：UI 明确提示「请先转换为 JPEG」；记为已知限制并在 README 说明。**S3 修正（2026-12-10）**：Windows 行为改为「尽力解码、失败才提示」——实测 Win11 26H2（含系统 HEVC）可解；注意像素可解 ≠ EXIF 可读，HEIC 的 EXIF 读取仍列 P1（WIC）。Linux 结论待验证。
- 三套 EXIF 来源（纯 Dart / Kotlin / Swift）需经 `ExifNormalizer` 统一键名，测试面扩大。
- 低端 Android 可能无 HEVC 解码 → 需 `heic_channel` 兜底与明确错误。

## 撤销条件

- M0 S4 显示 `package:exif` 对主流品牌 JPEG 覆盖不足 → 改为自研解析器（仍在 A 的分层内）；
- 用户反馈 Win/Linux HEIC 需求强烈 → 提前 WIC/libheif 工作（P1 → P0）；
- S3 显示 Android 平台解码 HEIC 失败率高 → `heic_channel` 升级为必选。

## 验证

- S3：iOS / macOS / Android（API 26、33+）HEIC 解码；Win/Linux 失败路径提示。
- S4：7 品牌 JPEG 关键字段非空率 100%；HEIC 经通道同等。
- W2 集成测试：通道返回的 EXIF 字段表。

## 决策回填（S3 部分已填，S4 已填）

| 字段 | 内容 |
| --- | --- |
| 当时假设 | A2（平台 HEIC 解码可用性）、A3（EXIF 覆盖）、A6/A7（选取与保存权限模型） |
| 实际结果 | **S3（2026-12-10）**：Android API 37（OPPO PKT110 真机）integration_test **4/4 HEIC 解码通过**（iPhone×2 + Android 拍摄 + 合成），PNG 对照排除假阴性；**Windows host（flutter_tester）意外可解**（Win11 26H2 + 系统 HEVC，IMG_5195 → 2566×3313）→ A2 的 Win 部分修正为「视系统 HEVC 编解码器而定」。未测：iOS/macOS（无环境，M3）、Android API 26（无设备）、Linux（无环境）。**S4（2026-12-10）**：7 品牌真实样片（Commons 原图）× 真 exiftool 13.67（原版同款 `-d` 调用）真值：`package:exif` 读取率 **72/72**，exiftool PrintConv 语义复刻一致率 **72/72**。实测定稿 7 项 W2 落地要求：键名映射 4 处差异（FocalLengthIn35mmFormat/Film、ExifImageHeight/Length、CreateDate/DateTimeDigitized、ShutterSpeed/ShutterSpeedValue）、三星尺寸写 0x0100、iPhone/富士/DJI 无 EXIF 尺寸需 JPEG SOF 兑底（exiftool [File] 组语义）、printable 格式不统一需 Normalizer 统一、Composite 派生陷阱（IPTC 日期）、时区跟处理机本地、`package:exif` 维护停滞（2023-10 后无发布） |
| 假设判定 | A2 **Android 部分成立**（平台解码可用 → `heic_channel` 维持按需兜底、不必选）；A2 **Windows 部分修正**（尽力解码 + 失败降级，多数 Win11 可解）；A3 **成立**：不触发自研解析器撤销条件；「封装隔离以降低替换成本」的决策被维护停滞事实强化 |
| 落空后的修正 | 无需（JPEG 侧）；W2 需落实 S4 的 7 项；产品行为修改：Windows HEIC 输入不再直接拒绝，改为尝试解码、失败才提示转 JPEG（00/02/05 已同步）；Linux 待验证 |
| 回填时间 | 2026-12-10（S3 部分 + S4；iOS/macOS/API26/Linux 部分待回填） |
