# semi-utils-x

> 跨平台照片水印与批量图像处理工具（Windows / Linux / macOS / Android / iOS）
>
> 正式名称 **LensMark**（Q1 已拍板），仓库目录暂沿用 `semi-utils-x`。

复刻并重构 [leslievan/semi-utils](https://github.com/leslievan/semi-utils)（Apache-2.0）的核心能力，以可视化、跨平台的形式重新交付。

## 项目状态

- [x] 原项目调研：`docs/research/semi-utils-analysis.md`
- [x] 设计方案：`docs/design/`（v1.1，Q1–Q7 已拍板）
- [x] M0 Spike（桌面侧）：**S2 ✅ S4 ✅ S5 ✅ S7 ✅**，S3 🟡（Android 37 + Win host 已验证），S6 部分；S1 待 Visual Studio——结论已回填 `01` §3.4/§5 与 ADR
- [x] W0 工程初始化（2026-12-10，commit `558a075`）：五端骨架 + 严格模式 + assets/fixtures + CI 骨架
- [ ] M1 核心引擎（W1 表达式与编解码 → W2 → W3 …）

## 下一步

1. **W1 表达式与编解码**（06 §3）：`ExpressionEvaluator`（从 `spike/lib/src/s5_evaluator.dart` 搬运+测试化）、`TemplateJsonCodec`、`Validator`（从 `spike/lib/src/s7_validator.dart`）、JSON Schema；`fixtures/expressions.yaml` 由 spike 真值生成（S5 的 21 组 groundtruth + dartout）
2. 补推 GitHub 启用 CI；S1（dart:ui 渲染性能）等 Visual Studio 后补测回填

## 工程结构（W0 后）

```text
lensmark（Flutter 3.50.2 · FVM）
├── lib/          app / design_system / core×9 / platform / features×5（见 docs/design/02 §2）
├── assets/       templates（7 模板）· logos（18）· fonts（W2）· schema（W1）
├── fixtures/     templates 副本 · security 向量（S7）· exif 真值（S4）
├── test/ · integration_test/
├── android/ ios/ windows/ macos/ linux/ · .github/workflows/ci.yml
├── spike/        M0 实验代码归档（S2/S3/S4/S5/S7 证据与结论）
└── docs/         research + design（00–06 + ADR）
```

## 开发命令

```bash
fvm flutter pub get
fvm flutter analyze      # 严格模式，零警告为出口标准
fvm flutter test
fvm flutter build apk --debug   # Android（JDK 21 已在 android/gradle.properties 锁定）
```

## 文档导航

| 文档 | 说明 |
| --- | --- |
| `docs/research/semi-utils-analysis.md` | 原项目功能、架构、模板系统、移植挑战的完整调研 |
| `docs/design/README.md` | 设计方案入口：项目启动信息、决策摘要、已拍板事项、术语表 |
| `docs/design/00-overview.md` | 定位、成功标准、范围（P0/P1/P2）、行为契约、功能映射 |
| `docs/design/01-tech-stack.md` | 框架候选矩阵、反选论证、事实 vs 假设、关键库选型、验证清单 |
| `docs/design/02-architecture.md` | 分层架构、模块边界、领域模型、渲染引擎与流水线语义、批量任务、安全 |
| `docs/design/03-template-schema.md` | 模板 JSON 兼容规范、表达式文法、17 个处理器参考、编辑器映射、导入校验 |
| `docs/design/04-ui-design.md` | 设计语言「Quiet Frame」、信息架构、桌面/移动线框、状态与交互 |
| `docs/design/05-platform-adaptation.md` | 五端能力矩阵、平台通道、EXIF 归一化、相册/分享/生命周期、打包分发 |
| `docs/design/06-roadmap.md` | Spike 清单、里程碑、Wave 计划、风险登记、验收矩阵、未验证项 |
| `docs/design/adr/` | ADR-001 框架 · 002 渲染引擎 · 003 模板兼容 · 004 HEIC/EXIF 平台策略 |
