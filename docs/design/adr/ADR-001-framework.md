# ADR-001 · 应用框架选 Flutter

- **日期**：2026-12-10 · **状态**：已决策（待 M0 Spike 回填）· **关联**：`01-tech-stack.md`

## 决策点

用一个代码库覆盖 Windows / Linux / macOS / Android / iOS 五端，同时满足高性能图像合成、预览=导出的 WYSIWYG、系统级 EXIF/HEIC 访问，并由 glm-5.3 执行编码。

## 候选方案

A. Flutter（Dart）· B. Tauri 2 + Rust + Web · C. Compose Multiplatform（Kotlin）· D. React Native + Electron

## 事实 vs 假设

| 类型 | 内容 | 来源 / 验证 |
| --- | --- | --- |
| 事实 | Flutter 官方支持五端 | flutter.dev |
| 事实 | dart:ui 提供 GPU 加速的模糊/阴影/渐变/圆角/多样式文本 | dart:ui API |
| 事实 | `toByteData` 无 JPEG 格式；dart:ui 仅根 isolate 可用 | dart:ui / Flutter 文档 |
| 假设 | 中端 Android 12MP 导出 ≤ 8s | M0 S1 |
| 假设 | 各平台 HEIC 解码可用性如 05 §1 所述 | M0 S3 |

## 选择：A. Flutter

## 选择理由

1. 唯一同时满足 C1–C4（见 01 §1）的**单语言**方案；预览与导出走同一 Canvas。
2. `multi_rich_text` 多段异样式文本 ↔ `ParagraphBuilder` 天然映射。
3. 移动端相册/分享/保存均有维护中插件，平台通道面小。
4. Dart 强类型 + 单代码库 + 严格 analyzer，适合 LLM 编码（C6）。

## 反选论证

- **B. Tauri 2**：Canvas2D 预览与 tiny-skia 导出两套度量，违反 WYSIWYG（C3）；移动端插件需手写 Kotlin/Swift；HEIC 需 libheif 五端交叉编译；三语言并存抬高 LLM 失败率。
- **C. Compose Multiplatform**：同为 Skia 无决定性优势；iOS 刚稳定、桌面 JVM 常驻内存高；Gradle KMP 配置对 LLM 不友好。
- **D. RN + Electron**：两套 UI、图像处理全靠原生、维护成本最高。

## 接受的代价

桌面包体 ~30MB；渲染串行（dart:ui 限制）；Windows/Linux 无 HEIC；桌面「原生感」需额外打磨；文本度量与 Pillow 不同（以本产品 WYSIWYG 为准）。

## 撤销条件

1. M0 S1 显示中端 Android 12MP 导出 > 12s 且无法优化至预算内；
2. dart:ui CJK 大字号出现不可修复的字形/度量缺陷；
3. Flutter 桌面在某目标平台出现阻塞性缺陷且 3 个月无修复。

## 验证

M0 Spike S1–S5；W3 Golden 对照原版输出。

## 决策回填（待填）

| 字段 | 内容 |
| --- | --- |
| 当时假设 | 见上表 |
| 实际结果 | _M0 结束时填写_ |
| 假设判定 | _命中 / 落空 / 未验证_ |
| 落空后的修正 | _ |
| 回填时间 | _ |
