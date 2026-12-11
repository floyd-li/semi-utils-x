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

## W5 下一步（06 §3，桌面 UI）

1. `lib/design_system/`：Quiet Frame Token（04 §2 色彩/字体/形状）+ 基础组件
2. `lib/app/`：MaterialApp + 主题（暗/亮跟随系统）+ go_router + ProviderScope
3. 三栏布局：照片库（选择/拖放 desktop_drop/缩略图）+ 预览画布（缩放/对比）+ 检查器（模板库/布局/文字/外观/画面）+ 输出 Tab + 状态栏
4. i18n 骨架（l10n.yaml + ARB zh/en）
5. 验证：Widget 测试 + Golden 截图矩阵；桌面冒烟清单

## 关键文件

- spike 对照：`spike/bin/s4_exif_coverage.dart`（格式化器实现 + 映射表）、`spike/README.md` S4（7 项 W2 落地要求）
- 环境：FVM 3.50.2；`flutter test` 需 NO_PROXY=localhost；Android 构建走 gradle.properties 锁定的 JDK21

## 未完成 / 阻塞

- CI 实际运行（待推 GitHub）；S1 待 Visual Studio；applicationId owner 段待发布前定
