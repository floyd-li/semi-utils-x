# Handoff · W0 完成 → W1 表达式与编解码

## 已完成（带证据）

- **设计**：调研 + 设计方案 v1.1（Q1–Q7 拍板：LensMark/琥珀/HEIC v1.1/zh+en/TestFlight/Apache-2.0/保留 EXIF v1.1）
- **M0 Spike（桌面侧）**：S2 ✅（JPEG 编码 12MP AOT 523ms/4:2:0）、S4 ✅（72/72，exiftool 13.67 真值，W2 七项落地）、S5 ✅（21/21 逐字节 + 回灌 7/7）、S7 ✅（33/33）、S3 🟡（Android API37 4/4 + Win host 意外可解→A2 修正）；S6 部分（image ✅/exif ⚠️ 停滞）；S1 ⏸ 待 VS。结论已回填 01/02/03/05/06 + ADR-002/003/004
- **W0 工程初始化**（2026-12-10，commit `558a075`）：五端 Flutter 骨架、严格模式（analyze 零警告）、lib/ 分层目录、assets（7 模板+18 Logo）、fixtures（S4/S5/S7 资产）、CI 骨架、build apk ✓

## W1 下一步（06 §3）

1. `lib/core/template/`：`ExpressionEvaluator`（搬运 `spike/lib/src/s5_evaluator.dart` → 严格模式适配 + Logo 清单 Env 注入（S7 定稿））、`TemplateJsonCodec`、`Validator`（搬运 `spike/lib/src/s7_validator.dart`）
2. `assets/schema/template.schema.json`（03 §2 规则）
3. `fixtures/expressions.yaml`：从 spike S5 真值生成（21 组 groundtruth + dartout + contexts.json）
4. 测试：表格驱动 + `fixtures/security/` 16 向量全拒 + 7 模板 round-trip 语义等价（W1 出口）

## 关键文件

- 设计：`docs/design/06-roadmap.md` §3（Wave 计划）、`03-template-schema.md`（文法/兼容）
- Spike 成果：`spike/README.md`（索引）、`spike/lib/src/s5_evaluator.dart`、`spike/lib/src/s7_validator.dart`、`spike/python/s5_ground_truth.py`
- 环境：FVM 3.50.2；Android 构建 JDK 21（`android/gradle.properties` 锁定）；NO_PROXY 需设（flutter test）

## 未完成 / 阻塞

- CI 实际运行（待推 GitHub）；iOS/macOS/Linux 本机构建（CI 验证）
- S1（dart:ui 渲染性能）待 Visual Studio（用户暂缓；A1 桌面预算仅有编码侧证据）
- applicationId owner 段、仓库改名 lensmark：发布前决策
