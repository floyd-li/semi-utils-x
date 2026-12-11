# Handoff · W1 完成 → W2 EXIF 与资产

## 已完成（带证据）

- **W0**：五端骨架 + CI（commit 558a075/06da9fb）
- **M0 Spike**：S2/S4/S5/S7 ✅、S3 🟡（Android37+Win）、S1 ⏸ 待 VS；结论已回填 01/02/03/05/06 + ADR-002/003/004
- **W1 表达式与编解码（2026-12-10）**：128/128 全绿、analyze 零警告
  - `lib/core/template/`：model / json_codec / validator / expressions.dart（公共 API）+ expressions/ 六文件
  - `fixtures/`：expressions.yaml（44 用例）+ expected_render/（21 组原版真值）+ security/（16 向量）
  - `assets/schema/template.schema.json`
  - 实测修正：weights/offset 负数合法；含 `{{` 的二次解析字段跳过静态校验（03 已回填）

## W2 已完成（2026-12-10）

- core/exif/（image_size/exif_tool_keys/exif_normalizer/focal_35mm/exif_reader）+ core/fonts/ + core/logos/ + platform/exif_channel.dart（契约）
- 157/157 全绿；7 样片 101/101 字段 = 真 exiftool；Roboto 测试字体可从 spike/upstream/config/fonts 拷入
- 语义决策：ExifImageWidth 别名键输出主图尺寸（不跟随 exiftool -j 缩略图怪值）；Focal35 计算兜底无真实样本（公式单测）

## W3 已完成（2026-12-10/11，B1+B2+收尾）

- 17 处理器全量（text/watermark/merger 为 B2）；端到端 7/7 尺寸=原版；**SSIM 7/7 ≥ 0.9**（`fixtures/ssim_report.json`）
- 模糊校准定稿：σ=radius、`ImageFilter.blur`+clamp（MaskFilter 教训见 daily）
- Noto Sans SC（OFL）+ Roboto 已入 assets/fonts 并注册
- e2e 测试含 LENSMARK_DUMP=1 模式（dump rawRgba 供 SSIM）

## W4 已完成（2026-12-11）

- core/encode/（jpeg[Isolate 纯值闭包]/png/settings）+ core/jobs/（BatchJob 进度/取消/失败继续）+ core/storage/output_sink（冲突三策略）+ render_engine 接口化
- 分段基准：12MP 1127ms 总（预算 38%）——bench_report.json 入库
- M1 核心引擎 **W1–W4 全部完成**；M0 S1（dart:ui 渲染性能）实际已被 W3/W4 的端到端与基准覆盖（12MP 1127ms ≪ 3s 预算），A1/A4 桌面侧结论可回填

## 已完成 Wave（2026-12-10/11 全景）

| Wave | 内容 | 证据（commit） |
| --- | --- | --- |
| W0 | 五端骨架/严格模式/CI 骨架 | 558a075 |
| W1 | 表达式求值器/Codec/Validator（128 测） | d2f50dc |
| W2 | EXIF 归一化/尺寸兜底/字体别名/Logo（101 字段=exiftool） | 2ebc7b5 |
| W3 | 17 处理器 + 端到端 7/7 + SSIM 7/7 ≥0.9 | 27c1d9f/a290c85/0d25bff |
| W4 | JPEG(Isolate)/PNG/BatchJob/OutputSink + 基准 38% 预算 | bb55d5a |
| W5 | Quiet Frame 设计系统 + 三栏桌面壳 + 导出流 + 真渲染预览 | 37d29a2/6ed2079 |
| W6 部分 | 移动三步流 + AssetPicker + 真机四轮修复 + 导出闭环（gal/share）+ picker 追加 + HEIC 端到端 ✅ + 生命周期持久化 | 8193c48/2eec5a2/cb5e872/fd7b85e/2d3c16f/cf9a160 |
| W7 部分 | JSON 编辑器 + 用户模板库 + 可视化编辑器（SlotGrid/TextSegmentList/VariablePicker/ColorField + undo/redo + JSON 联动） | 9bffd38/91cfa12/a669d8b |
| W8 部分 | 用户 README + Android release APK + lint 归零 | 4c7e9ce/5b69c0b |

## W6/W7/W8 剩余（按优先级）

1. W7 剩余：移动编辑步骤底部面板（04 §3：布局/文字/外观/画面，复用 VisualEditor——移动端目前无编辑器入口，桌面检查器已有）；桌面/真机可视化验证（Windows VS 待装）；可视化工具栏补「另存为」
2. W6 尾项：ExifChannel 平台通道（HEIC EXIF，Kotlin androidx.exifinterface ~100 行 + Swift ImageIO；注入点=RenderInput.exif 调用方分流）；集成测试（S3 环境，OPPO 已接）
3. W8 收尾：五端打包 CI（GitHub Actions 实跑）/商店清单/i18n zh+en（flutter_localizations）/应用图标/README 截图
4. M0 S1 补测（Visual Studio → Windows 桌面构建后 S1 数字并入 01 §3.4）

## W7 关键实现备忘（2026-12-11）

- 编辑器状态：templateEditorProvider（json + undo/redo 快照栈，深度 50）；applyMerging 供文本逐字输入（不刷栈）
- **Riverpod 大坑：Notifier.build 里 watch 依赖会导致 provider 随自身回写重建（undo 栈清空）**——只 ref.listen（不 watch）+ 值比较防循环；_selfWrite flag 因通知异步时序不可靠已废弃
- watermark_model：解析失败/非水印模板 → ok=false（UI 引导 JSON 模式）；回写保持 rich_text/multi_rich_text 原形态，未知键透传

## 关键环境/坑备忘

- FVM Flutter 3.50.2；Android 构建 JDK21（android/gradle.properties org.gradle.java.home）+ **kotlin.incremental=false**（缓存锁）
- `NO_PROXY=localhost` 必须设（flutter test WebSocket）；console GBK → 输出重定向文件 + python 双编码读
- material_ui（桌面壳）与 flutter/material（移动子树/wechat picker）**两棵 MaterialApp 子树隔离**——AppBar/Localizations 类型不同源
- flutter_test 跨测试 rootBundle 顺序污染 → FutureProvider overrideWith 注入
- MaskFilter（alpha 蒙版）≠ ImageFilter（像素内容）——整图模糊必须后者

## 关键文件

- spike 对照：`spike/bin/s4_exif_coverage.dart`（格式化器实现 + 映射表）、`spike/README.md` S4（7 项 W2 落地要求）
- 环境：FVM 3.50.2；`flutter test` 需 NO_PROXY=localhost；Android 构建走 gradle.properties 锁定的 JDK21

## 未完成 / 阻塞

- CI 实际运行（待推 GitHub）；S1 待 Visual Studio；applicationId owner 段待发布前定
