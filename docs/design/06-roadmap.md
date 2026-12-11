# 06 · 路线图与执行计划

## 1. 里程碑总览

| 里程碑 | 名称 | 出口标准（可验收） | 预估 |
| --- | --- | --- | --- |
| **M0** | Spike 验证 | `01` §5 的 S1–S7 全部有实测结论；更新 ADR 的事实/假设表 | 3–5 天 |
| **M1** | 核心引擎 | 17 处理器 + 表达式求值器 + 编解码器完成；原版 7 模板 round-trip 与渲染 Golden 通过；`flutter test` 全绿 | 2 周 |
| **M2** | 桌面 UI | macOS/Windows/Linux 跑通「选图 → 预览 → 编辑 → 导出」；三栏 + 对比框 + 模板库 + 检查器 | 2 周 |
| **M3** | 移动 UI + 平台集成 | Android/iOS 跑通三步流；HEIC 选取/EXIF/保存相册/分享可用 | 2 周 |
| **M4** | 编辑器完整 + 资产管理 | 可视化编辑器全部字段；模板导入导出；用户字体/Logo（P1） | 1.5 周 |
| **M5** | 打磨与发布 | 暗/亮主题、中/英、首启引导、五端打包产物、CI 绿 | 1.5 周 |
| **v1.1** | HEIC（Win/Linux）、保留 EXIF 选项、更多 Logo | — | 后续 |

> 预估为单人 + AI 的日历时间，按每 Wave 独立验证推进；任一 Wave 未达出口标准不进入下一 Wave。

## 2. M0 Spike 清单

| ID | 问题 | 方法 | 通过标准 | 决策影响 |
| --- | --- | --- | --- | --- |
| S1 | dart:ui 渲染 12MP 性能 | 最小 Flutter 工程：解码 → 圆角/阴影/模糊条/4 段文字/Logo → `toImage` → rawRgba；记录分段耗时 | 桌面 ≤ 3s、中端 Android ≤ 8s（含编码） | 超标 → 启用原生编码通道 / 调整最大边长默认 |
| S2 | `package:image` JPEG 编码 | 12MP rawRgba → `JpegEncoder` in `Isolate.run`；检查色度抽样支持。**✅ 2026-12-10 通过**：AOT 中位 523ms（photo）/ 1087ms（噪声最坏）；4:2:0 支持（SOF 验证）；A1/A5 成立（`spike/README.md`） | 桌面 ≤ 3s；A1/A5 判定 | 不支持抽样 → 记为偏差或改原生 |
| S3 | HEIC 解码 | iOS / macOS / Android（API 26 与 33+ 各一）解码 HEIC；Win/Linux 确认失败路径。**🟡 2026-12-10 部分通过**：Android API 37 4/4 ✓（OPPO 真机，integration_test）；Windows host 可解（A2 修正：视系统 HEVC，尽力解码）；待 iOS/macOS/API 26/Linux（`spike/flutter_heic/`） | A2 判定 | 决定 `heic_channel` 是否必须 |
| S4 | EXIF 覆盖 | 7 品牌样片 JPEG → `package:exif`；HEIC → 平台通道。**✅ 2026-12-10 通过**（JPEG 部分）：7 品牌 Commons 原图 × 真 exiftool 13.67 真值，读取率 72/72 + 格式化一致率 72/72；W2 落地 7 项发现（`spike/README.md`）；HEIC 待 S3 | 关键字段非空率 100% | 不足 → 自研解析器 |
| S5 | 模板兼容 | 原版 7 模板：求值器解析 + 渲染；导出 JSON → 原版 Python 执行。**✅ 2026-12-10 通过**：Dart 求值器与原版 Jinja2 逐字节一致（21/21）；回灌 7/7（`spike/README.md`） | 7/7 通过 | 文法缺口 → 补文法 |
| S6 | 依赖健康 | 逐一检查入库依赖的发布时间 / CVE / 许可 | 全部通过 | 替换不健康依赖 |
| S7 | 安全面 | 导入恶意/越界模板与路径；检查无 `eval`。**✅ 2026-12-10 通过**：33/33（表达式 12 + 值注入 2 + 恶意模板 16 + 误杀对照 2 + 静态 1）；对照实证原版 Jinja2 非沙箱逃逸（`spike/README.md`） | 全部被拒绝/降级 | 补校验 |

Spike 代码放 `spike/`（不进 `lib/`），结论回填 `01-tech-stack.md` §3.4 与对应 ADR 的「决策回填」。

## 3. Wave 执行计划

| Wave | 内容 | 依赖 | 验证（证据类型） |
| --- | --- | --- | --- |
| **W0** 工程初始化 | Flutter 工程（五端）、`analysis_options` 严格模式、FVM 锁版本、CI 骨架、`fixtures/` 原版 7 模板与合成样片 | M0 | `flutter analyze` 零警告；CI 三平台构建通过（命令 + 退出码）。**✅ 2026-12-10 本地全过**（analyze 零警告 / test 通过 / build apk --debug 成功；CI 待推送到 GitHub 后验证）；commit `558a075`（360 文件） |
| **W1** 表达式与编解码 | `ExpressionEvaluator`、`TemplateJsonCodec`、`Validator`、JSON Schema | W0 | 单元测试：`fixtures/expressions.yaml` 全部用例；7 模板 round-trip 语义等价（测试报告）。**✅ 2026-12-10 完成**：128/128 全绿（44 表达式用例 + 21 组渲染逐字节 = 原版 Jinja2 真值 + Codec/Validator/Schema）；实测修正：weights/offset 负数合法、含 `{{` 的二次解析字段跳过静态检查 |
| **W2** EXIF 与资产 | `ExifReader`（JPEG/PNG）、`ExifNormalizer`、`exif_channel`（Kotlin/Swift）、`FontRepository`、`BrandLogoResolver` | W1 | 样片单元测试；集成测试（Android/iOS）读取 HEIC EXIF 字段（API 响应）。**✅ 2026-12-10 完成（JPEG/PNG 侧）**：7 样片 101/101 字段与真 exiftool 一致（宽于 S4 口径的键集）；SOF/IHDR 兑底、Focal35 计算公式、字体别名、Logo 匹配全测；HEIC 通道契约就绪（`platform/exif_channel.dart`），Kotlin/Swift 实现与集成测试随 W6 |
| **W3** 流水线与渲染 | `PipelineExecutor`、17 个处理器、`RenderEngine`（scale 感知）、文本/模糊/阴影校准 | W1, W2 | Golden：每处理器最小样例 + 7 模板 × 3 样片；SSIM ≥ 0.9（非文字区）。**✅ 2026-12-11 完成**：17 处理器全量 + 端到端 7/7 尺寸=原版 + **SSIM 7/7 PASS**（全图 0.944–0.963，非文字块 91.7–99.3%；blur 校准：σ=radius，ImageFilter 而非 MaskFilter）；报告 `fixtures/ssim_report.json` |
| **W4** 编码与任务 | `JpegEncoder`（Isolate）/ PNG、`BatchJob`（Init/Step/Poll/Cancel）、`OutputSink`（目录） | W3 | 单测 + 基准脚本输出（解码/渲染/编码分段耗时）；取消 ≤ 1 张内停止。**✅ 2026-12-11 完成**：编码 7 测（SOF 4:2:0 硬验证/质量/冲突三策略）+ 任务 5 测（进度/失败继续/取消 ≤1 张）+ 分段基准（12MP 口径 1127ms 总耗时 = 预算 38%：解码 133/渲染 46/编码 948，`spike/fixtures/output/bench_report.json`） |
| **W5** 桌面 UI | 设计系统 Token、三栏布局、照片库（选择/拖放/缩略图）、预览画布（缩放/对比）、检查器（模板库 + 布局/文字/外观/画面）、输出 Tab、状态栏 | W4 | Widget 测试 + Golden 截图矩阵；桌面冒烟清单（截图 + 步骤） |
| **W6** 移动 UI 与集成 | 三步流、底部面板、`wechat_assets_picker`、`gal`、`share_plus`、生命周期持久化 | W5 | 集成测试：选图 → 导出 → 相册存在（真机/模拟器截图）。**🟡 2026-12-11 部分完成**：三步流 UI + 断点分发（<800 MobileFlow）+ picker 接线 + 断点/组件冒烟 5 测；gal/share_plus 依赖已入、真机集成测试（S3 环境下）待做；**架构要点**：移动子树自带 material 系 MaterialApp（wechat picker 与 material_ui 的 Localizations 类型隔离边界） |
| **W7** 编辑器完整与资产 | 槽位编辑全字段、撤销/重做、模板另存/导入/导出、用户字体/Logo（P1） | W5 | 单元 + Widget 测试；导入原版模板 7/7 成功；导出 JSON 原版可执行 |
| **W8** 打磨与发布 | 主题、i18n、首启引导、五端打包脚本、README/使用说明、CI 发布流水线 | W6, W7 | 五端产物构建成功；商店/Release 检查清单；人工冒烟 |

轮次控制：每 Wave 默认 3 轮、安全上限 6 轮、每轮 ≤ 3 改动点；Wave 边界写 `.ai-memory/handoff.md`（已完成带证据 / 相关文件 / 未完成 / 阻塞）。

## 4. 风险登记册

| # | 风险 | 概率 | 影响 | 触发信号 | 缓解 | 负责 |
| --- | --- | --- | --- | --- | --- | --- |
| R1 | 移动端渲染超预算 | 中 | 高 | S1 超标 | 降采样默认、原生编码、分块 | 架构 |
| R2 | 表达式文法缺口（原模板用了未覆盖语法） | 中 | 中 | S5 失败 | 文法表驱动，补用例 | 开发 |
| R3 | EXIF 覆盖不足（`package:exif`） | 中 | 中 | S4 < 100% | 自研解析器预案 | 开发 |
| R4 | 文本度量与原版差异导致"不等价" | 高 | 低 | Golden 文字区差异 | 定义"视觉等价"口径（00 §2） | 架构 |
| R5 | LLM 生成的平台通道缺陷 | 中 | 中 | 集成测试失败 | 通道契约化 + 单测 + 集成测试 | 测试 |
| R6 | 字体/Logo 许可争议 | 低 | 中 | 评审发现 | 仅 OFL/Apache 字体；Logo 可改下载包 | 产品 |
| R7 | Flutter 版本升级破坏 Golden | 中 | 低 | CI 波动 | 锁版本、Golden 分平台基线 | 架构 |
| R8 | 桌面"非原生感" | 中 | 低 | 用户反馈 | 细化桌面交互（右键、快捷键） | 设计 |
| R9 | iOS 分发受阻（无开发者账号） | 中 | 中 | Q5 决策 | 源码构建文档 + TestFlight 预留 | 产品 |

## 5. 验收测试矩阵

| 维度 | 用例 | 证据 |
| --- | --- | --- |
| 功能 | 7 内置模板渲染；17 处理器各自最小样例；编辑器字段 → 模板 JSON → 渲染一致 | Golden + 单测报告 |
| 兼容 | 原版 7 模板导入 7/7；导出 JSON 原版 Python 执行成功 | CI job 日志 |
| 性能 | 12MP 导出耗时（桌面/Android）；预览首帧；批量 50 张 UI 响应 | 基准脚本 JSON + DevTools timeline |
| 平台 | 五端冒烟：选图 → 预览 → 编辑 → 导出 → 打开结果 | 每端截图 + 步骤清单 |
| 隐私 | 输出文件 EXIF 段为空；Android manifest 无 INTERNET；iOS 沙盒无网络 | 自动化检查 + 清单 |
| 安全 | 恶意模板/路径被拒；表达式无副作用 | 单测 |
| 可用性 | 5 名用户无文档完成导出（桌面 ≤ 4 步，移动 ≤ 5 步） | 走查记录 |
| UI | 暗/亮 × 中/英 × 三断点 截图矩阵；设计走查清单 | Golden |

## 6. 未验证项（强制披露）

| 项 | 状态 | 验证时间 |
| --- | --- | --- |
| A1 `package:image` JPEG 编码性能与色度抽样 | 未验证 | M0 S2 |
| A2 各平台 HEIC 解码可用性 | 未验证 | M0 S3 |
| A3 纯 Dart EXIF 覆盖度 | 未验证 | M0 S4 |
| A4 中端 Android 导出耗时 | 未验证 | M0 S1 |
| A5 `Isolate.run` 中使用 `package:image` | 未验证 | M0 S2 |
| A6 `wechat_assets_picker` 免权限路径 | 未验证 | M0 S3 / M3 |
| A7 `gal` 权限模型 | 未验证 | M0 S3 / M3 |
| `lucide_icons` 包可用性 | 未验证 | W0 |
| Wayland 拖放 | 未验证 | M0（并入 S3 桌面部分） |
| Pillow 高斯模糊 radius ↔ σ 映射 | 未验证（Golden 校准） | W3 |

## 7. LLM 协作约定（编码阶段，glm-5.3）

| 约定 | 说明 |
| --- | --- |
| 任务粒度 | 每个 Wave 拆为 ≤ 10 个原子任务，每任务先列「目标 / 边界 / 验收口径」再编码 |
| 可读性 | 文件头 3 行说明职责；单文件 ≤ 300 行；禁止万能 try/catch；命名用领域术语（§README 术语表） |
| 测试先行 | `core/*` 每模块先写表格驱动测试再实现；Golden 用 `--update-goldens` 分平台生成并提交 |
| 验证证据 | 每个任务交付必须附：命令 + 退出码 + 输出，或测试用例数/通过数 |
| 禁止事项 | 不引入新依赖未经 `01` §4 表更新与许可检查；不改 `core/` → `features/` 依赖方向 |
| 记忆 | `.ai-memory/daily.md` 追加决策与坑；Wave 边界 `handoff.md` |

## 8. 下一步

1. ~~用户评审本方案，拍板 README「待确认事项」Q1–Q7。~~ **已完成**（2026-12-10，全部按建议）。
2. 启动 **M0 Spike** S1–S7（输出回填到 `01` §3.4 与 ADR「决策回填」）；Spike 代码放 `spike/`。
3. Spike 通过后进入 W0 工程初始化。
