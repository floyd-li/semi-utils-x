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

## W3 下一步（06 §3）

1. `lib/core/pipeline/`：PipelineExecutor（复刻 start_process 语义：all_buffer/select/merger 收集）+ 17 Processor + RenderContext（02 §4）
2. `lib/core/render/`：RenderEngine（dart:ui Canvas，预览=导出；scale 感知）+ 文本/模糊/阴影校准（Pillow σ↔MaskFilter.radius 映射表）
3. `lib/core/fonts/`：正式引入 Inter/NotoSansSC（OFL 下载至 assets/fonts，pubspec 声明）+ FontLoader（loadFontFromList 注册，rich_text 用）
4. Golden：每处理器最小样例 + 7 模板 × 3 样片（--update-goldens 分平台基线）
5. 对照：spike/upstream 的 start_process 渲染 7 模板输出作像素级参照（scripts/compare_with_original.py 的数据源）

## 关键文件

- spike 对照：`spike/bin/s4_exif_coverage.dart`（格式化器实现 + 映射表）、`spike/README.md` S4（7 项 W2 落地要求）
- 环境：FVM 3.50.2；`flutter test` 需 NO_PROXY=localhost；Android 构建走 gradle.properties 锁定的 JDK21

## 未完成 / 阻塞

- CI 实际运行（待推 GitHub）；S1 待 Visual Studio；applicationId owner 段待发布前定
