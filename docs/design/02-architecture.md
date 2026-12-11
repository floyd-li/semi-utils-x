# 02 · 系统架构

> 对应决策记录：[`adr/ADR-002-render-engine.md`](adr/ADR-002-render-engine.md)、[`adr/ADR-003-template-compat.md`](adr/ADR-003-template-compat.md)

## 1. 架构原则

1. **引擎与 UI 分离**：`core/` 不依赖 `package:flutter/widgets.dart`，渲染只用 `dart:ui`；UI 层通过 `CustomPainter` / `RawImage` 包装。
2. **模板即数据**：内部以类型化模型（`Template` / `WatermarkTemplate`）编辑，持久化与交换用原版兼容 JSON。
3. **单一渲染路径**：`RenderEngine.render(request)` 同时服务预览与导出，仅 `scale` 不同。
4. **平台差异接口化**：所有平台能力经 `platform/` 下的接口暴露，UI 与 core 不感知具体平台。
5. **不可信输入全部校验**：导入的模板、字体、图片、Logo 走校验与限额；表达式求值器不具图灵完备性、无副作用。
6. **少抽象、文件小**：单文件 ≤ 300 行；只在出现 ≥ 2 个实现时引入接口（如 `OutputSink`：目录 / 相册 / 分享）。

## 2. 分层与目录结构

```
semi-utils-x/
├── pubspec.yaml / analysis_options.yaml / l10n.yaml
├── assets/
│   ├── templates/            # 原版 7 模板（ASCII 文件名 + 元数据表）
│   ├── schema/template.schema.json
│   ├── fonts/                # Inter / NotoSansSC / Roboto（OFL, Apache-2.0）
│   └── logos/                # 品牌 Logo（沿用原版 20 个 + 后续扩展）
├── lib/
│   ├── app/                  # MaterialApp、主题、路由、本地化、DI（ProviderScope）
│   ├── core/                 # ★ 纯 Dart + dart:ui，不依赖 widgets
│   │   ├── exif/             # ExifReader（JPEG/PNG 纯 Dart）、ExifNormalizer（exiftool 键名）、FocalLength35mm
│   │   ├── fonts/            # FontRepository（内置 + 用户）、字体别名表、FontLoader
│   │   ├── logos/            # BrandLogoResolver（Make → 资源）、用户 Logo
│   │   ├── template/         # Template / ProcessorNode 模型、TemplateJsonCodec、ExpressionEvaluator、Validator
│   │   ├── pipeline/         # PipelineExecutor（复刻 start_process 语义）、17 个 Processor、RenderContext
│   │   ├── render/           # RenderEngine（预览/导出统一入口）、缩放策略、内存管理
│   │   ├── encode/           # JpegEncoder（Isolate）、PngEncoder、EncodeSettings
│   │   ├── jobs/             # BatchJob、JobState、进度流、取消、结果汇总
│   │   ├── storage/          # Settings、用户数据目录、模板库、缓存（LRU 缩略图）
│   │   └── errors.dart       # 类型化错误（TemplateError / ExifError / DecodeError / EncodeError / OutputError）
│   ├── platform/             # 平台通道实现 + 接口
│   │   ├── exif_channel.dart       # HEIC EXIF（Kotlin/Swift）
│   │   ├── heic_channel.dart       # HEIC 解码兜底（移动端，按需）
│   │   ├── gallery.dart            # 保存相册（gal）
│   │   ├── share.dart              # 系统分享（share_plus）
│   │   └── desktop/                # 文件/目录选择、拖放、打开输出位置
│   ├── features/
│   │   ├── library/          # 照片队列：添加、缩略图、状态、排序/移除
│   │   ├── editor/           # 预览画布 + 检查器（模板库 / 布局 / 文字 / 外观 / 画面）
│   │   ├── export/           # 导出设置、进度、结果、打开位置/相册/分享
│   │   ├── settings/         # 主题、语言、默认输出、字体/Logo 管理（P1）
│   │   └── onboarding/       # 首次启动引导（3 卡）
│   └── main.dart
├── packages/                 # 可选：独立 Dart 包（如 expression_evaluator 便于单测/复用）
├── test/                     # 单元 + Golden（core 为主）
├── integration_test/         # 每端冒烟
├── fixtures/                 # 合成 EXIF 样片、原版 7 模板、对照输出
├── android/ ios/ macos/ windows/ linux/
├── scripts/                  # 基准、对照原版、打包
└── docs/
```

### 2.1 依赖方向图（单向无环）

```
app/ ──────────────▶ features/* ──────────────▶ core/* ──▶ platform/*(接口) ──▶ 原生
                      │                        │                      ▲
                      └──(仅 UI 组件)──▶ design_system/     platform/(实现) ──▶ 原生插件
core/*  ✗─▶ features/*, app/            （core 不知道 UI）
core/render ─▶ core/pipeline ─▶ core/template ─▶ core/exif, core/fonts, core/logos
core/jobs ─▶ core/render, core/encode, platform/(OutputSink, Gallery, Share)
```

### 2.2 模块边界审查（`software-project` 第三步点五）

| 维度 | 检查结论 | 违规信号 | 严重度 |
| --- | --- | --- | --- |
| 依赖方向 | `core → platform` 仅依赖接口；`features → core` 单向；无循环 | — | 通过 |
| 接口契约 | core 对外暴露 `RenderEngine`、`PipelineExecutor`、`ExifReader`、`TemplateJsonCodec`、`BatchJob`；禁止 features 直接调用 `Processor` 内部 | — | 通过 |
| 数据持有 | 模板库归 `core/storage`；任务状态归 `core/jobs`；设置归 `core/storage`；UI 仅读模型 + 发意图 | — | 通过 |
| 变更半径 | 新增一个处理器：仅 `pipeline/processors/` + 注册表 + 测试（1 模块）；新增一个平台能力：`platform/` 接口 + 实现（2 模块） | — | 通过 |
| 术语一致性 | 统一使用：Processor / Node / Slot / Bar / Buffer / Expression（见 README 术语表）；禁止"filter"与"processor"混用指代节点 | — | 通过 |

## 3. 领域模型

```dart
class PhotoItem {
  final String id;
  final PhotoSource source;        // FileSource(path) | AssetSource(id) | BytesSource(bytes)
  final int? width, height;        // 解码后尺寸（含 EXIF 方向修正）
  final ExifData? exif;
  final PhotoStatus status;        // pending | loading | ready | failed
  final String? error;
}

typedef ExifData = Map<String, String>;   // exiftool 键名；值统一为字符串（与 Jinja 渲染语义一致）

class Template {
  final String id;                 // 稳定 ID（内置: 'builtin.standard1'；用户: uuid）
  final String name;
  final List<ProcessorNode> nodes;
  final TemplateMeta? meta;        // 作者/描述/缩略图
  final EditorState? editor;       // 可视化编辑器状态（放在 "x" 命名空间，原版忽略）
}

class ProcessorNode {
  final String processorName;      // 对应 JSON processor_name
  final Map<String, Object?> params; // 原样参数（字符串可含 {{ }}）
}

class WatermarkTemplate {          // 可视化编辑器的类型化视图（编解码到 ProcessorNode 链）
  final BarStyle bar;              // 位置/高度比/边距/背景(纯色|模糊)/圆角/分隔线
  final List<TextSlot> textSlots;  // 4 槽，每槽 0..n 段
  final List<LogoSlot> logoSlots;  // 3 槽：auto(品牌) | custom(资源) | none
  final FrameStyle frame;          // 留白比例/底色、圆角、阴影
}

class ExportSettings {
  final OutputFormat format;       // jpeg | png
  final int quality;               // 1..100，默认 60（与原版一致）
  final int maxEdge;               // 最大边长，默认 8192
  final NamingRule naming;         // "{stem}_wm" + 冲突策略 skip|overwrite|number
  final OutputSink sink;           // DirectorySink | GallerySink | ShareSink
}

class RenderRequest {
  final PhotoItem photo;
  final Template template;
  final double scale;              // 1.0 导出；预览 = previewEdge / max(photoEdge)
  final ui.Image image;            // 已按 scale 解码的位图
  final ExifData exif;
  final FileContext file;          // path / dir / name
}
```

## 4. 渲染引擎与流水线（复刻 `start_process` 语义）

### 4.1 执行语义（必须与原版一致，见 `core.py:293-329`）

```
nodes   = template.nodes（求值后）
buffer₀ = [输入图]                       # all_buffer[0]
output  = buffer₀
lastMerger = -1
for idx, node in nodes:
    if node 有 select:                    # JSON 数组，引用 all_buffer 下标
        nodeBuffer = flatten(all_buffer[i] for i in select)
    elif processor(node).category != merger:
        nodeBuffer = output               # 继承上一节点输出
    else:
        nodeBuffer = flatten(all_buffer[lastMerger+1 .. idx])
        lastMerger = idx
    output = processor(node).process(ctx(nodeBuffer, node.params, exif, file))
    all_buffer.append(output)             # 下标 idx+1
result = output[0]
```

- 预览时 `scale < 1`：**所有"长度"参数乘以 scale**（含 `vw/vh` 结果与绝对 px，如 `shadow_radius: "100"`）。为与原版一致，导出时 scale = 1。
- 文本渲染遵循原版：以基础字号排版 → 按 `trim` 裁切 → **缩放到 `height` 像素高**（粗体 ×1.13）；段高因此确定，与字体度量差异无关。

### 4.2 `dart:ui` 实现映射

| 原版处理器（Pillow） | dart:ui 实现 | 备注 |
| --- | --- | --- |
| `blur`（GaussianBlur radius） | `Paint()..imageFilter = ImageFilter.blur(σ, tileMode: clamp)` | **W3 校准定稿**：σ = radius×1.0（box×3 近似 vs 真高斯的实测最优）；注意 MaskFilter 只模糊 alpha 蒙版、对不透明图无效（W3 实测教训） |
| `rounded_corner` | `canvas.clipRRect` 后绘制；输出透明角 | 导出前与"底色"合成，避免透明变黑 |
| `shadow` | `canvas.drawShadow(path, color, elevation, true)` 或模糊 RRect | padding = 2×radius，与原版一致 |
| `margin` / `margin_with_ratio` | 新画布 `drawColor` + `drawImage` 偏移 | `ratio` 支持 `w:h` 或缺省取 EXIF 宽高比 |
| `trim` | 读 rawRgba（可先降采样）→ 纯 Dart 求 bbox → 裁切 | 原版基于 numpy；语义"裁除近背景色" |
| `resize` | `instantiateImageCodec(targetWidth/Height)` 解码级缩放或 `drawImageRect(quality: high)` | 大图优先解码级缩放，避免走样 |
| `solid_color` / `gradient_color` | `drawPaint` + `Gradient.linear/radial/sweep`（easing 自定义） | `interpolate_method` 对应缓动函数 |
| `rich_text` / `multi_rich_text` | `ParagraphBuilder` 逐段排版，按 `text_spacing` 横向拼接 | 段高 = `height`；`text_alignment` 决定纵向对齐 |
| `image`（ImageLoader） | `instantiateImageCodec` | Logo/图片 |
| `watermark` | 画布 + 条背景（纯色或模糊裁片）+ 4 槽文本 + 3 槽 Logo + 分隔线 | 布局常量沿用：条高默认 12% 图高、`common_spacing` 2% 画布宽、文本高 30% 条高 |
| `watermark_with_timestamp` | 文本绘制于 (93% 宽, 95% 高) 右对齐 | 高度默认 2% 图高 |
| `alignment` / `concat` | 纯 Dart 布局计算 + `drawImage` | 四方向 + 权重重排 |

### 4.3 渲染流程（导出）

```
PhotoItem → Source.resolveBytes() → [HEIC? → platform 解码] → instantiateImageCodec(targetEdge)
  → RenderEngine.render(RenderRequest(scale=1))  → ui.Image
  → toByteData(rawRgba) → JpegEncoder(Isolate) / toByteData(png)
  → OutputSink.write(bytes, name) → 结果记录
```

- 预览：同一流程，`scale ≈ previewEdge/maxEdge`，结果 `ui.Image` 直接显示；防抖 120ms。
- 内存：任一时刻仅持有一张全分辨率 `ui.Image`；处理完立即 `dispose()`；预览图 LRU ≤ 8 张。

## 5. 模板系统（详见 `03-template-schema.md`）

- `TemplateJsonCodec`：JSON ↔ `Template`（含 `"x"` 扩展命名空间）。
- `ExpressionEvaluator`：Jinja2 子集文法（变量/函数/过滤器/方法/索引/切片/`or`/列表字面量），无副作用、无循环、无自定义函数注册；错误带位置。
- `Validator`：JSON Schema + 限额 + 路径安全 + 枚举校验；导入返回结构化报告。
- `BrandLogoResolver`：`Make` 小写子串匹配资源文件名（与原版一致），未匹配 → `default.png`/空。

## 6. 批量任务模型（`core/jobs`）

```
BatchJob(id, items, settings)
  state: idle → running ⇄ paused → completed | cancelled | failed
  Init   : create job, 校验输出位置与空间
  Step   : 逐项 → 渲染 → 编码 → 写出（每项完成发 Progress）
  Poll   : 进度流 (done/total, 当前项, 耗耗, 预计剩余)
  Cancel : 标志位；在"渲染前/编码后"两个检查点响应，≤ 1 张图内停止
  Report : 成功列表 / 失败(原因) / 跳过(原因)
```

- 错误策略：单项失败继续；磁盘满 / 权限拒绝 → 暂停并询问（重试 / 换位置 / 取消）。
- 移动端生命周期：v1 前台处理；切后台提示；系统中断后任务进入 `paused`，回前台可续（已完成项不重做）。
- 桌面关闭窗口：运行中需确认。

## 7. 错误处理与日志

| 类型 | 场景 | UI 呈现 |
| --- | --- | --- |
| `TemplateError(node, slot, position, message)` | 表达式语法/未知函数/未知处理器/参数越界 | 检查器红色错误卡，点击定位槽位；导出时阻止并提示 |
| `ExifError` | 解析失败 | 徽标「无拍摄信息」，继续渲染（变量走 default） |
| `DecodeError` | 损坏/不支持格式（含 HEIC 解码失败：Linux v1、Windows 无系统 HEVC） | 队列项置灰 + 原因；HEIC 给转换指引 |
| `EncodeError` | 内存不足/编码失败 | 单项失败，记录 |
| `OutputError(kind: permission|disk|exists|cancelled)` | 写出失败 | 对话框：重试 / 更换位置 / 跳过 / 取消 |

日志：`logger` 分级；桌面写 `applicationSupport/logs/app-YYYYMMDD.log`，保留 7 天；处理器级耗时监控（对应原版 `__init_subclass__` 计时）输出到调试面板。

## 8. 存储与数据

| 数据 | 位置 | 格式 |
| --- | --- | --- |
| 设置（主题/语言/默认导出/最近模板） | `shared_preferences` | 键值 |
| 用户模板 | `<appSupport>/templates/*.json` | 原版兼容 JSON（含 `x`） |
| 用户字体 / Logo | `<appSupport>/fonts`、`<appSupport>/logos` | 文件；索引 JSON |
| 缩略图缓存 | `<cache>/thumbs/` | JPEG，LRU 500MB 上限 |
| 临时输出（分享用） | `<cache>/export/<jobId>/` | 任务结束后清理 |

## 9. 安全与隐私

- **输出默认不含 EXIF**（F5）。「保留拍摄参数（剔除 GPS）」为 P1 / v1.1（Q7 已拍板）。
- 无网络权限声明；`share_plus` 调起系统面板属系统行为。
- 模板导入：≤ 1MB、≤ 50 节点、文本 ≤ 2,000 字符、`font_path`/Logo 路径只能在应用资源或用户目录内解析（拒绝绝对路径与 `..`）。（S7 已验证：`spike/fixtures/security/` 16 向量全部拒绝，合法模板与 `x` 扩展键无误杀）
- 字体/Logo 文件：格式校验（magic bytes）+ 大小上限（字体 20MB、Logo 5MB）。校验器实现属 W2 `FontRepository`（S7 已定规则与向量）。
- 表达式求值器：纯函数，无 I/O、无循环、无对象构造；深度 ≤ 32、长度 ≤ 1,024。求值为**单遍**——值中出现的 `{{ }}` 不再解析（防注入，S7 实测）；`auto_logo` 的 Logo 清单由 Env 注入，求值器内不做文件系统 I/O。

## 10. 可观测性与调试

- 调试开关（设置 → 高级）：显示每节点耗时、导出节点中间结果（对应原版 `save_buffer`）。
- 性能基准脚本：`scripts/bench/` 输出 JSON 报告（解码/渲染/编码分段耗时）。
- 兼容对照：`scripts/compare_with_original.py` 用原版 Python 渲染同样板，输出并排图。

## 11. 测试策略

| 层 | 方式 | 重点 |
| --- | --- | --- |
| `expression_evaluator` | 单元测试（表格驱动） | 原版 7 模板中出现的全部表达式 |
| `template_json_codec` | 单元测试 | 7 模板 round-trip 语义等价；`x` 命名空间保留 |
| `pipeline` | Golden 测试 | 每处理器最小样例；`select`/merger 语义 |
| `exif` | 单元测试 + 样片 | 合成 EXIF 图（Pillow 生成）+ 真机样片 |
| `render` 整体 | Golden + SSIM | 7 模板 × 3 样片 |
| 平台通道 | 集成测试（每端） | HEIC EXIF 字段、保存相册、分享 |
| UI | Widget 测试 + Golden | 主题、断点、状态卡 |
