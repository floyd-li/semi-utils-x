# 01 · 技术选型

> 对应决策记录：[`adr/ADR-001-framework.md`](adr/ADR-001-framework.md)
> 选型原则：基于本项目约束给结论，不做通用推荐；每个高影响决策附反选论证、事实/假设分离与撤销条件。

## 1. 约束回顾（选型输入）

| # | 约束 | 来源 |
| --- | --- | --- |
| C1 | 五端（Win/Linux/macOS/Android/iOS）单代码库，共享 ≥ 90% | 用户需求 |
| C2 | 图像合成需高性能：高斯模糊、阴影、渐变、圆角、自定义字体富文本，作用于 12–50MP 图像 | 产品核心 |
| C3 | 预览与导出必须同一渲染器（WYSIWYG），否则水印排版工具失去可信度 | 产品核心 |
| C4 | 需系统级 EXIF/HEIC 访问能力（移动端 JPEG/HEIC 为主） | 产品核心 |
| C5 | 不引入 GPL 依赖（exiftool 为 GPL + Artistic） | 合规 |
| C6 | 由 glm-5.3 执行编码：偏好强类型、生态成熟、训练语料充足、平台特有代码少的技术栈 | 工程约束 |
| C7 | 离线、隐私优先，无服务端 | 产品定位 |

## 2. 候选框架矩阵

评分：✅ 满足 · ⚠️ 有条件满足 · ❌ 不满足

| 维度 | A. Flutter | B. Tauri 2 + Rust + Web | C. Compose Multiplatform | D. React Native + Electron |
| --- | --- | --- | --- | --- |
| C1 五端覆盖 | ✅ 官方支持 | ✅ 2.0 起支持（移动端 2024 转稳定） | ✅ 桌面/Android 稳定，iOS 2025 转稳定 | ⚠️ 两套 UI（RN + Electron） |
| C2 合成性能 | ✅ dart:ui/Impeller GPU；原生解码 | ⚠️ CPU（tiny-skia SIMD）；GPU 需 wgpu 自建 | ✅ Skia（移动 GPU / 桌面 skiko） | ❌ 全靠原生模块 |
| C3 预览=导出 | ✅ 同一 Canvas | ❌ Canvas2D 预览 vs tiny-skia 导出，两套度量 | ✅ 同一 Skia | ❌ |
| 富文本段（multi_rich_text） | ✅ `ParagraphBuilder` 多样式 | ⚠️ cosmic-text 自建排版 | ✅ AnnotatedString | ⚠️ |
| C4 EXIF/HEIC | ✅ 纯 Dart + 平台通道 | ⚠️ Rust HEIC 需 libheif（五端交叉编译） | ⚠️ 平台 API 需 cinterop | ✅ 原生模块 |
| C6 LLM 编码友好 | 高：单语言、样本多、热重载 | 中：Rust 借用/异步/FFI + 移动插件手写 | 中低：Gradle KMP 配置易错、iOS 新 | 中：JS + 原生双栈 |
| 语言数 | 1（+ 通道片段） | 3（Rust/TS/Kotlin·Swift） | 1–2（Kotlin + 少量 Swift） | 2–3 |
| 构建复杂度 | 低–中 | 高（五端 Rust 交叉编译） | 高（KMP Gradle） | 高 |
| 桌面包体 | ~20–40MB | ~5–15MB | ~60MB+（JVM） | ~80MB+ |
| 移动端成熟度 | ✅ | ⚠️ 年轻，插件少 | ⚠️ iOS 刚稳定 | ✅ |

## 3. 决策：**A. Flutter**

### 3.1 选择理由（需求匹配）

1. **唯一同时满足 C1–C4 的单语言方案**：dart:ui Canvas 提供 GPU 加速的模糊（`MaskFilter.blur`）、阴影（`drawShadow`）、渐变（`Gradient`）、圆角（`clipRRect`）、多样式文本（`ParagraphBuilder` + `loadFontFromList`），且预览与导出走同一代码路径（C3 天然成立）。
2. **文本段模型天然匹配**：原版 `multi_rich_text` = 多段异字体/颜色文本横向拼接，正是 `Paragraph` 样式切换 + 自绘拼接的强项。
3. **移动端成熟**：相册多选、保存相册、分享均有维护中的插件，平台通道代码面小（EXIF 读取 ≈ 100 行/平台）。
4. **LLM 编码友好（C6）**：Dart 强类型 + 单代码库 + `flutter analyze` 严格模式，可把大多数错误在编译期暴露；glm-5.3 对 Flutter 语料充足。
5. **桌面 UI 表现力**：自绘引擎可精确实现「现代简洁」的自定义设计语言，不受 WebView/原生控件样式差异影响。

### 3.2 反选论证（为何不是 B / C / D）

**B. Tauri 2 + Rust + Web**
- **两套渲染器违背 C3**：预览用 WebView Canvas2D，导出用 tiny-skia，二者文字度量、模糊半径语义（CSS `blur(σ)` vs 高斯 radius）、渐变插值各不相同，排版工具的 WYSIWYG 会出现可见漂移。若强行统一为服务端 tiny-skia 渲染预览位图，则失去前端文本编辑的即时性。
- **移动端短板**：相册多选、保存相册、分享需自写 Kotlin/Swift 插件；WebView 调试链路长；三语言并存使 LLM 编码的失败率与排障成本最高。
- **HEIC 需 libheif 五端交叉编译**（Android NDK / iOS / 桌面），与 C6 冲突。
- *何时应选 B*：团队为 Rust 背景、以桌面为主、对包体积极敏感。

**C. Compose Multiplatform**
- **同为 Skia，无决定性优势**：C2/C3 与 Flutter 等价，但 iOS 支持刚稳定（2025），生态（文件/相册选择器等）薄弱，桌面端 JVM 常驻内存 300MB+。
- **构建系统对 LLM 不友好**：Gradle KMP 脚本（source sets、cinterop、Compose 编译器版本矩阵）版本漂移频繁，glm-5.3 在此易出错且难自检。
- *何时应选 C*：团队为 Kotlin/Android 背景，且已有 Compose 经验。

**D. React Native + Electron**：两套 UI、图像处理全靠原生模块、五端维护成本最高，直接淘汰。

### 3.3 接受的代价

| 代价 | 影响 | 缓解 |
| --- | --- | --- |
| 桌面包体 ~30MB | 可接受 | 发布时说明；使用 `--split-debug-info --obfuscate` |
| `dart:ui` 仅根 isolate 可用 → 渲染串行 | 批处理无法多 isolate 并行 | 渲染异步化（`Picture.toImage` 在 raster 线程）、编码放 `Isolate.run`、UI 不阻塞；桌面并行留作 v1.1 实验（多 engine 方案待验证） |
| Windows/Linux 无 HEIC 解码 | 桌面 iPhone 用户需转换 | v1.1：WIC / libheif；UI 明确提示 |
| 桌面「桌面感」细节需打磨 | 右键菜单、多窗口、拖放 | `desktop_drop`、`context_menu` 区域自绘；v1 单窗口 |
| 文本度量与 Pillow 不同 | 与原版输出存在少量差异 | 以本产品 WYSIWYG 为准；兼容测试用「视觉等价」而非像素相等 |

### 3.4 事实 vs 假设（含验证方式）

| ID | 类型 | 内容 | 来源 / 验证 |
| --- | --- | --- | --- |
| F1 | 事实 | Flutter 官方支持 Windows/macOS/Linux/Android/iOS | flutter.dev 平台支持页 |
| F2 | 事实 | dart:ui 提供 `MaskFilter.blur`、`Gradient`、`clipRRect`、`drawShadow`、`ParagraphBuilder`、`loadFontFromList` | dart:ui API 文档 |
| F3 | 事实 | `ui.Image.toByteData` 仅支持 PNG 与 raw RGBA 系列格式，**无 JPEG** | `ImageByteFormat` 枚举 |
| F4 | 事实 | dart:ui 与平台插件仅在根 isolate 可用 | Flutter isolates 文档 |
| F5 | 事实 | 原版输出 `.convert("RGB").save(quality, subsampling)`，不保留 EXIF | `processor/core.py:327` |
| F6 | 事实 | 原版模板 = 整段 Jinja 渲染后再 `json.loads`；`select`/`offsets` 为 JSON 字符串二次解析 | `app.py:204-205`、`core.py:305` |
| A1 | 事实（S2 已验证 2026-12-10） | `package:image` 4.13.1 JPEG 编码 12MP：q90 + 4:2:0 AOT 桌面中位 **523ms**（photo 类）/ 1087ms（纯噪声最坏），最贵配置 1827ms；`JpegChroma.yuv420` 支持 4:2:0（输出 SOF 实测 Y=2x2、Cb/Cr=1x1）；测于 i5-12400 · Windows 11 · AOT | `spike/bin/s2_jpeg_encode.dart`；预算 ≤ 3s 通过，原生编码预案不启用 |
| A2 | 事实（S3 部分验证 2026-12-10） | Flutter 平台解码器可解 HEIC：**Android API 37（OPPO PKT110）4/4 样片通过**（iPhone×2 + Android heif + 合成）；**Windows host 意外可解**（Win11 26H2 + 系统 HEVC，flutter_tester）→ 语义修正：「视系统 HEVC 而定，失败降级」而非「必然不支持」；iOS/macOS（ImageIO）、Android API 26、Linux 未测（无环境，iOS 留 M3） | `spike/flutter_heic/`（integration_test + host test）；`heic_channel` 维持按需兜底定位 |
| A3 | 事实（S4 已验证 2026-12-10） | `package:exif` 3.3.0 对 7 品牌样片关键字段读取率 **100%**，exiftool PrintConv 语义复刻一致率 **100%**（真值 = exiftool 13.67 同款调用）；但实测定稿 7 项 W2 落地要求（键名映射 4 处、三星 0x0100 写法、iPhone/富士/DJI 需 SOF 尺寸兑底、printable 格式不统一、Composite 派生陷阱、时区跟处理机本地、包维护停滞） | `spike/bin/s4_exif_coverage.dart`、`spike/README.md` S4 |
| A4 | 部分事实（W4 2026-12-11） | 桌面 12MP 全链路 1127ms（预算 38%）；中端 Android 待真机（M3 集成测试） | `spike/fixtures/output/bench_report.json` |
| A5 | 事实（S2 已验证 2026-12-10） | `Isolate.run` 中编码可行、无 dart:ui 依赖（photo 651ms / noise 1052ms，与主 isolate 相当） | `spike/bin/s2_jpeg_encode.dart` mode=isolate |
| A6 | 假设 | `wechat_assets_picker` 在 Android 13+ 走系统 Photo Picker 免存储权限；iOS 走 PHPicker 免相册权限 | 插件文档 + M3 验证 |
| A7 | 假设 | `gal` 在 Android/iOS 保存到相册仅需「添加」权限（iOS）或无需权限（Android 10+ 分区存储） | 插件文档 + M3 验证 |

> 原假设 A1–A7（7 条）中，A1 / A5 已由 S2 实测转为事实；其余 5 条仍待 Spike 验证（A2/A3 → S3/S4，A4 → S1，A6/A7 → M3）。性能与平台类假设先做 Spike（M0）再拍板细节的结论不变；框架决策基于 F1–F4 已可成立。

### 3.5 撤销条件（框架级）

出现任一即重新评估（候选 C）：
1. Spike S1/S4 显示 dart:ui 路径在**中端 Android** 上 12MP 导出 > 12s 且无法通过降采样/分块优化至预算内；
2. dart:ui 文本渲染在 CJK 大字号下出现无法修复的字形/度量缺陷；
3. Flutter 桌面端在某目标平台出现阻塞性缺陷（如 Linux Wayland 下 `desktop_drop` 不可用且无替代）且 3 个月内无修复。

## 4. 关键库选型

原则：每个需求点只引入一个维护中的库；许可证须为 MIT/BSD/Apache/OFL；锁定版本；Spike 验证后入库。

| 层 | 需求 | 选型 | 许可 | 备选 | 备注 |
| --- | --- | --- | --- | --- | --- |
| 状态管理 | 队列/编辑器/设置/任务状态 | **Riverpod 2.x** | MIT | Bloc、Provider | 编译期安全、样板少；LLM 语料充足 |
| 路由 | 少量页面 + 深链/文件打开 | **go_router** | BSD | Navigator 2 手写 | 桌面「用应用打开 .json」深链 |
| 文件/目录选择（桌面） | 打开文件、选择输出目录 | **file_selector**（flutter.dev 官方） | BSD | file_picker | 官方维护，桌面支持好 |
| 拖放（桌面） | 拖入文件/文件夹 | **desktop_drop** | MIT | 自写通道 | Spike 验证 Wayland |
| 相册多选（移动） | 多选、HEIC、原图字节 | **wechat_assets_picker** | MIT | image_picker、photo_manager 直用 | 基于系统选择器；UI 可主题化 |
| 保存相册（移动） | 导出到相册 | **gal** | MIT | photo_manager editor | 轻量；需 iOS「添加」权限文案 |
| 系统分享（移动） | 分享导出结果 | **share_plus** | BSD | — | 官方 packages |
| JPEG 编码 | 质量、色度抽样 | **`package:image` `JpegEncoder`**（Isolate） | **MIT**（S6 更正；JPEG 编码器源自 jpgjs，Apache-2.0） | 平台通道原生编码（移动端后备） | **S2 已通过**：12MP q90/4:2:0 AOT 中位 523–1087ms；原生编码预案不启用，保留为移动端后备 |
| PNG 编码 | 无损导出 | **dart:ui `toByteData(png)`** | — | `package:image` | 原生速度 |
| EXIF（JPEG/PNG） | 解析元数据 | **`package:exif`**（封装于 `ExifReader`） | MIT | 自研 TIFF/EXIF 解析器 | 库更新慢，封装以降低替换成本；Spike 评估覆盖度 |
| EXIF（HEIC） | 移动/Apple | **平台通道**（Kotlin `ExifInterface` / Swift `ImageIO`） | — | 插件（HEIC 相关库多为 GPL/libheif 绑定） | ~100 行/平台 |
| 字体 | 内置 + 用户字体加载 | **`ui.loadFontFromList`** + 内置 Inter / Noto Sans SC / Roboto | OFL / Apache-2.0 | google_fonts（需网络，排除） | 离线优先，不用网络字体 |
| 图标 | UI 图标 | **Lucide**（`lucide_icons` 或 SVG 资源） | ISC | Material Icons | 线性简洁风格；Spike 确认包名与版本 |
| 本地设置 | 键值 | **shared_preferences** | BSD | json 文件 | 模板/用户资源用 JSON 文件 |
| 路径 | 应用目录 | **path_provider** | BSD | — | 官方 |
| 国际化 | 中/英 | **flutter gen_l10n（ARB）** | — | easy_localization | 官方工具链 |
| 日志 | 调试与诊断 | **logger** + 文件滚动（桌面） | MIT | — | 不接第三方崩溃上报（隐私） |
| 测试 | Golden / 集成 | **flutter_test**、**integration_test** | — | — | Golden 跨平台需 `flutter test --update-goldens` 分平台生成 |
| 测试数据 | fixtures/expressions.yaml 读取 | **yaml**（dev-only，3.1.4，2026-08 更新） | BSD-3 | — | W1 引入：读测试向量；不进产物 |
| 桌面窗口 | 尺寸/标题/最小尺寸 | **window_manager** | MIT | 自写通道 | 可选；Spike 评估必要性 |

**明确不引入**：`freezed`/`json_serializable`（模板参数需保持动态 Map 兼容原版，代码生成收益低；领域模型手写 `copyWith` 即可）、`get_it`（Riverpod 已覆盖）、`dio`/任何网络库（C7）、`sentry`（隐私，后置）。

## 5. 选型验证清单（M0 Spike 出口）

- [ ] **S1 渲染性能**：dart:ui 对 12MP 图执行「圆角 + 阴影 + 模糊条 + 4 段文字 + Logo」合成，记录桌面（M1 / 中档 x86）与中端 Android 耗时；预算 ≤ 3s / ≤ 8s（含编码）
- [x] **S2 编码路径** ✅（2026-12-10，`spike/bin/s2_jpeg_encode.dart`）：12MP AOT 中位 q90/4:2:0 = 523ms（photo）/ 1087ms（噪声最坏），最贵配置 1827ms，均 ≤ 3s；`JpegChroma.yuv420` 支持 4:2:0（SOF 验证）；`Isolate.run` 可行（A5）；原生编码预案不启用
- [ ] **S3 HEIC 解码** 🟡（2026-12-10 部分通过）：Android API 37 ✓ 4/4（含 iPhone/Android 拍摄样片）；Windows host ✓ 意外可解（系统 HEVC）→ 行为修正为尽力解码；**待**：iOS/macOS（M3 真机）、Android API 26（无设备）、Linux（无环境）、Windows 桌面 app 复核（S1/VS 后）
- [x] **S4 EXIF 覆盖** ✅（2026-12-10，`spike/`）：7 品牌样片（Commons 原图）× 真 exiftool 13.67 真值：读取率 72/72、格式化一致率 72/72；A3 成立，不触发自研解析器预案；W2 落地 7 项实测发现（见 `spike/README.md` S4）；HEIC 部分待 S3（平台通道）
- [x] **S5 兼容性** ✅（2026-12-10，`spike/`）：Dart 子集求值器渲染 7 模板 × 3 夹具与原版 Jinja2 **逐字节一致**（21/21，含解析后 JSON 深度相等）；导出 JSON（含 `x` 扩展键）回灌原版 `start_process` 7/7 成功，输出均为有效 JPEG
- [ ] **S6 依赖健康**：所有入库依赖近 12 个月有发布、无已知高危 CVE、许可证合规
- [x] **S7 安全面** ✅（2026-12-10，`spike/`）：33/33 通过——表达式攻击 12（拒绝/降级）、值注入 2（单遍求值不重解析）、恶意模板导入 16（全拒）、误杀对照 2（含 x 扩展）、静态 no-eval；对照实验实证原版 Jinja2 非沙箱会执行属性链逃逸；向量在 `spike/fixtures/security/`

## 6. 风险评估

| 风险 | 概率 | 影响 | 缓解 |
| --- | --- | --- | --- |
| 移动端大图渲染超预算 | 中 | 高 | 解码上限（默认最大边长 8192）、预览 2048、编码隔离；必要时原生编码通道 |
| `package:exif` 覆盖不足或维护停滞 | 中 | 中 | 封装接口；准备自研解析器预案（~500 行）；Spike 决定 |
| Win/Linux HEIC 缺失影响口碑 | 中 | 中 | 明确提示 + v1.1 计划；README 说明 |
| 字体许可争议 | 低 | 中 | 仅用 OFL/Apache 字体；别名映射原字体名 |
| Flutter 版本升级导致 Impeller 差异 | 低 | 中 | 锁定 SDK 版本（FVM）；Golden 分平台基线 |
| LLM 生成的平台通道代码缺陷 | 中 | 中 | 通道面小且契约化（`platform/` 接口 + 单测 + 集成测试） |

## 7. 迁移 / 学习成本

- Dart/Flutter：glm-5.3 语料充足；约束 `analysis_options.yaml` 严格模式 + `dart format`。
- 平台通道：Kotlin/Swift 各 ~100–200 行；Windows C++ 仅在 v1.1（HEIC）出现。
- 原版对照：CI 中保留 Python 环境运行原版 `start_process` 生成对照图（可选 job）。
