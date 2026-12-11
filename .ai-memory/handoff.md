# Handoff · W1 完成 → W2 EXIF 与资产

## 已完成（带证据）

- **W0**：五端骨架 + CI（commit 558a075/06da9fb）
- **M0 Spike**：S2/S4/S5/S7 ✅、S3 🟡（Android37+Win）、S1 ⏸ 待 VS；结论已回填 01/02/03/05/06 + ADR-002/003/004
- **W1 表达式与编解码（2026-12-10）**：128/128 全绿、analyze 零警告
  - `lib/core/template/`：model / json_codec / validator / expressions.dart（公共 API）+ expressions/ 六文件
  - `fixtures/`：expressions.yaml（44 用例）+ expected_render/（21 组原版真值）+ security/（16 向量）
  - `assets/schema/template.schema.json`
  - 实测修正：weights/offset 负数合法；含 `{{` 的二次解析字段跳过静态校验（03 已回填）

## W2 下一步（06 §3）

1. `lib/core/exif/`：ExifReader（package:exif 封装 + 键映射——S4 定稿 4 处差异 + `EXIF ImageWidth` 三星写法 + Thumbnail 前缀隔离）、ExifNormalizer（exiftool PrintConv 语义：FNumber %.1f、APEX 快门/光圈、Focal35 "N mm"、日期重格式化、时区跟处理机）、FocalLength35mm 计算兜底（0xA405 缺失时 FocalLength × 36/传感器宽）
2. `readJpegSofSize` 搬运（spike s4 → core/exif/，SOF 兜底）+ PNG 尺寸（IHDR）
3. `lib/core/fonts/`（FontRepository、别名表）、`lib/core/logos/`（BrandLogoResolver，assets/logos 装载）
4. `platform/exif_channel.dart` 接口（HEIC EXIF 通道契约，实现 W6）
5. 测试：fixtures/exif（manifest + exiftool_gt.json 已就位；样片 jpg 在 spike/fixtures/exif_samples——测试可直接引用该路径）

## 关键文件

- spike 对照：`spike/bin/s4_exif_coverage.dart`（格式化器实现 + 映射表）、`spike/README.md` S4（7 项 W2 落地要求）
- 环境：FVM 3.50.2；`flutter test` 需 NO_PROXY=localhost；Android 构建走 gradle.properties 锁定的 JDK21

## 未完成 / 阻塞

- CI 实际运行（待推 GitHub）；S1 待 Visual Studio；applicationId owner 段待发布前定
