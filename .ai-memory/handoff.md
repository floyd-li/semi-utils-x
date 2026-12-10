# Handoff · 设计评审完成 → M0 Spike

- **已完成（带证据）**
  - 原项目调研：`docs/research/semi-utils-analysis.md`（17 处理器、流水线语义、模板 schema、Jinja 语法面、输出不保留 EXIF）
  - 设计方案 v1：`docs/design/00–06` + `adr/ADR-001~004`
  - **Q1–Q7 已拍板（2026-12-10，全部按建议）**：Q1 LensMark · Q2 琥珀 + 双主题 · Q3 Win/Linux HEIC → v1.1 · Q4 zh+en · Q5 TestFlight 为主/源码构建兜底 · Q6 Apache-2.0 · Q7 保留 EXIF → v1.1；已回填 `docs/design/README.md`、`00` §1.2/§7、`02` §9、`05` §8、`06` §8、根 `README.md`
  - 一致性检查：链接可达；"17 个"计数统一
- **相关文件**：`docs/design/06-roadmap.md`（Spike 清单 §2、Wave 计划 §3）、`docs/design/01-tech-stack.md` §3.4（事实/假设表，Spike 后回填）
- **未完成**
  - M0 Spike S1–S7 实测与 ADR「决策回填」（代码放 `spike/`，不进 `lib/`）
  - W0 待定细节：`<owner>`（包名）、仓库目录是否更名 `lensmark`
- **阻塞**：无
- **环境**：FVM 4.3.2（`D:\tools\fvm`）+ Flutter 3.50.2 已装（`.fvmrc`）；VS 2022 未装 → S1 桌面构建待装；Android cmdline-tools 缺 → S3 待补；符号链接需开发者模式（仅 IDE）

## M0 Spike 进度

- [x] S2 JPEG 编码：**通过**（A1/A5 成立；4:2:0 支持；原生编码预案不启用）。证据：`spike/README.md`、`spike/bin/s2_jpeg_encode.dart`、回填于 `01` §3.4/§4/§5、ADR-002
- [ ] S1 渲染性能：待 Visual Studio（用户暂缓）
- [x] S5 模板兼容：**通过**（21/21 逐字节一致；回灌 7/7；4 个语义发现回填 03）。证据：`spike/README.md`、`spike/lib/src/s5_evaluator.dart`、`spike/python/s5_*.py`、回填于 01 §5、06 §2、ADR-003
- [ ] S6 依赖健康：image 包已查 ✅；其余依赖待 W0 引入时逐个查
- [x] S7 安全面：**通过**（33/33；Jinja 逃逸对照实证；16 向量在 `spike/fixtures/security/`）。回填于 01 §5、06 §2、02 §9、03 §3.3、ADR-003
- [x] S4 EXIF 覆盖：**通过**（72/72；A3 成立；W2 落地 7 项实测发现；真 exiftool 13.67 真值）。证据：`spike/README.md` S4、`spike/bin/s4_exif_coverage.dart`、回填于 01 §3.4/§5、03 §3.4、06 §2、ADR-004
- [x] S3 HEIC 解码：**部分通过**（Android API 37 真机 4/4 ✓；Windows host 意外可解 → A2 修正为尽力解码，已同步 00/02/05/ADR-004；heic_channel 维持按需）。证据：`spike/README.md` S3、`spike/flutter_heic/`；待 iOS/macOS（M3）、API 26、Linux、Windows 桌面复核（S1）
