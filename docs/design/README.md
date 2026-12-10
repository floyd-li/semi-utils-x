# semi-utils-x 设计方案

> 状态：**v1.1（Q1–Q7 已拍板，进入 M0 Spike）** · 撰写：glm-5.4 · 日期：2026-12-10（评审 2026-12-10）
> 输入材料：`docs/research/semi-utils-analysis.md`（原项目调研）
> 编码阶段模型：glm-5.3（本方案为其实现依据）

## 项目启动信息（总控模板）

| 项 | 内容 |
| --- | --- |
| **项目名称** | **LensMark**（Q1 已拍板；仓库目录暂沿用 `semi-utils-x`） |
| **初始需求** | 复刻 leslievan/semi-utils 的功能，做成可视化、跨平台工具，覆盖 Windows / Linux / macOS / Android / iOS；UI 现代简洁、风格自定；先设计后编码 |
| **项目类型** | 跨平台桌面 + 移动端 GUI 应用（本地离线、无服务端） |
| **技术栈** | Flutter（Dart）单代码库 + 少量平台通道（Kotlin / Swift / C++），详见 `01-tech-stack.md` |
| **是否存在终极功能** | 是 |
| **终极功能定义** | 用户在任一平台完成「选取照片 → 选择 / 可视化编辑模板 → 实时预览 → 批量导出带 EXIF 水印的图片」，且模板 JSON 与原版 semi-utils 双向兼容 |
| **技术约束** | ① 五端同一代码库，共享 ≥ 90%；② 不引入 GPL 依赖（替换 exiftool）；③ 预览与导出走同一渲染路径（WYSIWYG）；④ 性能预算：12MP JPEG 单张导出 ≤ 3s（桌面）/ ≤ 8s（中端 Android），预览首帧 ≤ 500ms；⑤ 输出默认剥离 EXIF（与原版一致），应用无网络上传行为 |
| **默认循环轮次** | 3 |
| **安全最大轮次** | 6 |
| **每轮最大改动点数** | 3 |
| **角色配置** | 用户（产品决策 / 验收）+ AI（主控 + 架构师 + 程序员 + 测试员） |

## 决策摘要（TL;DR）

1. **框架选 Flutter**：唯一同时满足「五端官方支持 + GPU 合成 + 预览与导出同一渲染器 + 富文本段天然映射」的方案；Tauri 2 / Compose Multiplatform 的反选论证见 `01-tech-stack.md` §3。
2. **渲染引擎基于 `dart:ui` Canvas**：模糊 / 阴影 / 渐变 / 圆角 / 自定义字体文本全部走 Skia/Impeller GPU 路径，`core/` 不依赖 widgets，UI 层仅做包装。
3. **模板系统兼容原版 JSON Schema**：保留「节点数组 + processor_name + Jinja 风格表达式」的数据模型；用自研 **Jinja2 子集表达式求值器**（非移植 Jinja）替代，杜绝 `eval`；原版 7 个模板可直接导入，我们导出的模板原版可读。
4. **EXIF / HEIC 分层策略**：JPEG/PNG 用纯 Dart 解析；HEIC 的元数据与解码走平台通道（Android `ExifInterface`/`ImageDecoder`，Apple `ImageIO`）；Windows/Linux 的 HEIC 支持列为 v1.1（已接受的限制与撤销条件见 ADR-004）。
5. **UI 设计语言**：中性 Zinc 灰阶 + 单一琥珀强调色，暗/亮双主题，8pt 栅格，卡片 12px 圆角；桌面「三栏 + 顶栏 + 状态栏」，移动端「选片 → 编辑 → 导出」三步流。

## 文档索引与阅读顺序

| # | 文档 | 内容 | 主要读者 |
| --- | --- | --- | --- |
| 0 | [`00-overview.md`](00-overview.md) | 定位、用户、可验收的成功标准、范围（P0/P1/P2、In/Out）、行为契约、与原项目功能映射 | 产品 / 全员 |
| 1 | [`01-tech-stack.md`](01-tech-stack.md) | 框架候选矩阵、反选论证、事实 vs 假设、关键库选型、选型验证清单、风险 | 架构 |
| 2 | [`02-architecture.md`](02-architecture.md) | 分层与目录、模块边界审查、领域模型、渲染引擎与流水线语义、批量任务、错误/存储/安全/可观测性 | 架构 / 开发 |
| 3 | [`03-template-schema.md`](03-template-schema.md) | 模板 JSON 兼容规范、表达式子集文法、17 个处理器参考与默认值、可视化编辑器模型映射、导入校验 | 开发 |
| 4 | [`04-ui-design.md`](04-ui-design.md) | 设计语言（色彩/字体/形状/动效）、信息架构、桌面与移动线框、状态设计、交互与可访问性 | 设计 / 前端 |
| 5 | [`05-platform-adaptation.md`](05-platform-adaptation.md) | 五端能力矩阵、平台通道清单、EXIF 字段归一化、相册/分享/生命周期、性能内存、打包分发与权限 | 开发 / 发布 |
| 6 | [`06-roadmap.md`](06-roadmap.md) | Spike 清单、里程碑、Wave 执行计划（带验证）、风险登记、验收矩阵、未验证项、下一步 | 全员 |
| A | [`adr/`](adr/) | ADR-001 框架 · ADR-002 渲染引擎 · ADR-003 模板兼容策略 · ADR-004 HEIC/EXIF 平台策略 | 架构 |

建议阅读顺序：`00 → 01 → 02 → 03 → 04 → 05 → 06`；ADR 在对应章节有链接，可按需查阅。

## 已拍板事项（2026-12-10 评审，全部按建议）

| # | 事项 | 结论 | 位置 |
| --- | --- | --- | --- |
| Q1 | 产品正式名称 | **LensMark**；落选 FrameTag（重名风险）、Semi Utils X（辨识度低） | `00` §1.2 |
| Q2 | 强调色与主题 | 琥珀强调色 + 暗/亮双主题，默认跟随系统 | `04` §2.1 |
| Q3 | Windows/Linux HEIC 是否必须进 v1 | **放 v1.1**（桌面相机 JPG 为主要场景） | ADR-004 |
| Q4 | 首发语言 | 简体中文 + 英文（ARB），其余后置 | `05` §9 |
| Q5 | iOS 分发方式 | **TestFlight 为主路径**（需 Apple 开发者账号）；无账号期间提供源码构建文档（对应 R9 缓解） | `05` §8 |
| Q6 | 项目许可证 | **Apache-2.0**（与原版及内置模板一致，保留署名） | `00` §7 |
| Q7 | 是否保留「输出保留 EXIF」选项 | **放 v1.1**（需写 EXIF，复杂度高） | `02` §9 |

## 术语表

| 术语 | 含义 |
| --- | --- |
| 处理器 / Processor | 模板节点中的一个处理步骤，分为 Generator（生成）/ Filter（变换）/ Merger（合并）三类 |
| 节点 / Node | 模板 JSON 数组中的一项，含 `processor_name` 与参数 |
| 水印条 / Bar | `watermark` 处理器在照片下方（或四周）生成的带文本与 Logo 的区域 |
| 槽位 / Slot | 水印条内的内容位置：4 个文本槽（left_top / left_bottom / right_top / right_bottom）+ 3 个 Logo 槽（left_logo / center_logo / right_logo） |
| 表达式 / Expression | 模板参数中 `{{ ... }}` 形式的 Jinja 风格占位 |
| 缓冲区 / Buffer | 流水线中处理器之间的图像列表；`all_buffer[0]` 为输入图 |
| 原版 | leslievan/semi-utils（Apache-2.0） |
