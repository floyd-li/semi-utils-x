# ADR-002 · 渲染引擎基于 dart:ui Canvas（预览与导出同一渲染器）

- **日期**：2026-12-10 · **状态**：已决策（W3 已回填：SSIM 出口达标）· **关联**：`02-architecture.md` §4

## 决策点

15+ 种图像处理器（模糊、阴影、渐变、圆角、自定义字体富文本、合成）如何在五端高效实现，并保证预览与导出一致。

## 候选方案

A. dart:ui Canvas / PictureRecorder（GPU）· B. `package:image` 纯 Dart 像素操作（CPU）· C. 各平台原生图形 API（CoreGraphics / Skia-Native / GDI+ / android.graphics）经通道调用

## 选择：A. dart:ui Canvas

## 选择理由

- 与 UI 同一引擎、同一字体栈、同一坐标系统 → **WYSIWYG 由构造保证**。
- 模糊/阴影/渐变/圆角均为 GPU 路径，12MP 级别可实时预览（降采样后）。
- 零平台特定代码；`core/` 仅依赖 dart:ui，可在 `flutter_test` 中做 Golden。

## 反选论证

- **B. 纯 Dart 像素操作**：高斯模糊与 LANCZOS 缩放在 12MP 上为秒级 CPU 负担，批量处理不可接受；文字排版需自建，风险高。仅保留为 **JPEG 编码** 的兜底实现。
- **C. 平台原生 API**：五套实现、五套字体与抗锯齿差异，预览与导出难以一致；维护与 LLM 编码成本最高。

## 接受的代价

- dart:ui 仅根 isolate → 渲染串行；通过异步 `toImage` 与 Isolate 编码保证 UI 流畅。
- 与 Pillow 的模糊半径、文字度量存在差异 → 用「视觉等价」口径（00 §2），并在 W3 用 Golden 校准 σ。
- `toByteData` 无 JPEG → 编码走 `package:image`（Isolate）或原生通道（性能预案）。

## 撤销条件

- M0 S1 证明 GPU 路径在目标移动设备上不达预算，且降采样后仍不达标；
- 发现 dart:ui 文本在 CJK 上的不可修复缺陷。

## 验证

- S1：分段耗时（解码 / 渲染 / 编码）。
- W3：每处理器 Golden；模糊 σ 校准表（Pillow radius → σ）。

## 决策回填（S2 部分已填，S1/W3 待回填）

| 字段 | 内容 |
| --- | --- |
| 当时假设 | 预览 ≤ 500ms、导出 ≤ 3s/8s；σ ≈ radius |
| 实际结果 | **编码段（S2，2026-12-10，i5-12400 AOT）**：12MP q90/4:2:0 中位 523ms（photo）/ 1087ms（噪声最坏），最贵配置 1827ms，均 ≤ 3s；`Isolate.run` 可行（A5）；4:2:0 支持（SOF 验证）。渲染段（S1）与 σ 校准（W3）未测，待 Visual Studio 安装后回填 |
| 假设判定 | 编码预算成立；「`toByteData` 无 JPEG」的代价被纯 Dart 编码覆盖，无 dart:ui 依赖风险 |
| 落空后的修正 | 无需（编码侧）；原生编码通道预案保留为移动端超预算后备（A4 待 S1 验证） |
| 回填时间 | 2026-12-10（S2 部分）；**W3 追加（2026-12-11）**：渲染段完成——17 处理器 + 端到端 7/7 尺寸=原版 + **SSIM 7/7 ≥ 0.9 出口达标**（全图 0.944–0.963）；模糊校准定稿 σ=radius（`ImageFilter.blur`，tileMode=clamp——MaskFilter 仅作用 alpha 蒙版对不透明图无效）；文本度量差异符合「视觉等价」口径（00 §2）；σ≈radius 待 W3 收尾后由 `fixtures/ssim_report.json` 持续回归 |
