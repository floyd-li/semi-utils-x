# semi-utils 原项目调研报告

> 调研对象：https://github.com/leslievan/semi-utils （commit 快照，2025-12 克隆）
> 调研目的：为跨平台重构版（semi-utils-x）提供功能基线与架构输入
> 原项目许可：Apache-2.0（可自由复刻与修改）；其内嵌的 exiftool 为 GPL v1 + Artistic License 2.0，**重构版必须规避该依赖**

## 1. 项目定位

semi-utils 是一个**照片批量水印与画质处理工具**：读取照片 EXIF 元数据（相机、镜头、参数、时间），按模板在照片上合成水印条（含相机品牌 Logo），支持留白、圆角、阴影、背景模糊等排版效果，批量输出压缩后的图片。

技术形态：Python (Flask) 启动本地 Web 服务 + 单页 HTML UI + Pillow 图像处理流水线 + exiftool 读 EXIF + Jinja2 渲染模板变量。桌面端通过 PyInstaller 打包（`build_win_pkg.spec` / macOS pkg workflow）。

代码量级：约 3500 行（app.py 416 + processor 1388 + core 426 + index.html 1247）。

## 2. 功能清单（从代码提取）

### 2.1 核心能力

| 能力 | 实现位置 | 说明 |
| --- | --- | --- |
| 批量水印合成 | `processor/filters.py: WatermarkFilter` | 9 宫格布局（left_top / right_top / left_bottom / right_bottom / right_logo），支持文字富文本段与 Logo 贴图、分隔符颜色、对齐方式 |
| EXIF 读取 | `core/util.py: get_exif` | 调用内嵌 exiftool 二进制，返回全量 EXIF 字典 |
| 品牌 Logo 自动匹配 | `config/logos/` | 20 个品牌 Logo（canon/nikon/sony/fujifilm/leica/dji/apple/hasselblad/olympus/panasonic/pentax/ricoh/xmage 等），按相机制造商自动选择，可自定义 |
| 模板系统 | `config/templates/*.json` | JSON 描述水印布局，Jinja2 变量（如 `{{exif.CameraModelName}}`）注入 EXIF 值，带 default/replace 过滤器 |
| 图像处理流水线 | `processor/core.py` | `PipelineContext` + 处理器链：Generator → Filter → Merger，按模板 JSON 中 `processor_name` 逐节点执行 |
| HEIC 输入支持 | `core/util.py: convert_heic_to_jpeg` | HEIC 先转 JPEG 再处理 |
| 质量压缩 | `config.ini: quality / subsampling` | JPEG 质量（默认 60）与色度采样配置 |
| 批量并行处理 | `app.py` ThreadPoolExecutor | 多线程逐文件处理，实时进度 |
| 配置持久化 | `core/configs.py` configparser | 输入/输出目录、质量、模板名等存 config.ini |
| 模板管理 | `core/util.py: get/save/list_templates` | 内置 7 个模板，可另存为用户模板 |

### 2.2 处理器（Pipeline Processors）全集

**Generators（生成画布/内容）**

| 处理器 | 功能 |
| --- | --- |
| `solid_color` | 纯色画布（`width`/`height`/`color`） |
| `gradient_color` | 渐变画布（`direction`: horizontal/vertical/diagonal/radial；`interpolate_method`: linear/ease_in/ease_out/ease_in_out，numpy 实现） |
| `rich_text` | 富文本行（`text`/`font_path`/`height`=100/`is_bold`/`color`/`trim`） |
| `multi_rich_text` | 多段富文本（`text_segments[]`/`text_alignment`/`text_spacing`/`height`，每段独立样式，如尼康红 Z 高亮） |
| `image`（类名 ImageLoader） | 加载图片（`path` 为字符串或列表：照片或 Logo） |

**Filters（变换/装饰）**

| 处理器 | 功能 |
| --- | --- |
| `blur` | 高斯模糊（`blur_radius` 默认 5；背景模糊水印条的核心） |
| `resize` | 缩放（`width`+`height` 或 `scale`） |
| `crop` | 裁剪（`width`/`height`，默认原图尺寸；`offset` [x,y]，默认居中，自动夹取边界） |
| `trim` | 自动裁除纯色背景（`trim_left/right/top/bottom` 默认 true；前景 bbox 检测） |
| `margin` | 四周留白（px）+ `margin_color` |
| `margin_with_ratio` | 按比例留白（`ratio` "w:h"，缺省取 EXIF 宽高比） |
| `watermark` | 水印条合成到照片（含 4 文本槽 + 3 Logo 槽、分隔线、对齐） |
| `watermark_with_timestamp` | 右下角时间戳文本（位于 93% 宽 / 95% 高，高度默认 2% 图高） |
| `rounded_corner` | 圆角（`border_radius` 默认 10px） |
| `shadow` | 阴影（`shadow_radius` 默认 30，`shadow_color`） |

**Filters（变换/装饰）**

| 处理器 | 功能 |
| --- | --- |
| `blur` | 高斯模糊（背景模糊水印条的核心） |
| `resize` | 缩放（最长边/比例） |
| `trim` | 自动裁除纯色背景（前景 bbox 检测） |
| `margin` | 四周留白（px） |
| `margin_with_ratio` | 按比例留白（照片尺寸的百分比） |
| `watermark` | 水印条合成到照片（含圆角、阴影、间距） |
| `watermark_with_timestamp` | 带时间戳的水印（folder_name+时间类模板使用） |
| `rounded_corner` | 圆角 |
| `shadow` | 阴影 |

**Mergers（多元素合并）**

| 处理器 | 功能 |
| --- | --- |
| `alignment` | 对齐合并（`horizontal_alignment`/`vertical_alignment`： start/center/end；`offsets`；`weights`；透明背景） |
| `concat` | 拼接合并（`direction`: HORIZONTAL / VERTICAL / DIAGONAL / RADIAL；`alignment` 默认 bottom；`spacing` 默认 10；`background`） |

> 合计 **17 个处理器**：alignment, blur, concat, crop, gradient_color, image, margin, margin_with_ratio, multi_rich_text, resize, rich_text, rounded_corner, shadow, solid_color, trim, watermark, watermark_with_timestamp。

### 2.3 模板 JSON Schema（以 standard1 为例）

```jsonc
[
  {
    "left_top":    { "processor_name": "multi_rich_text", "text_segments": [ { "text": "{{exif.CameraModelName}}", "color": "black", "font_path": "fonts/AlibabaPuHuiTi-2-85-Bold.otf", "is_bold": true } ] },
    "left_bottom": { "processor_name": "rich_text", "text": "{{exif.LensModel}}", "color": "#242424" },
    "right_top":   { "processor_name": "rich_text", "text": "{{exif.FocalLengthIn35mmFormat}} f/{{exif.FNumber}} {{exif.ShutterSpeed}}s ISO{{exif.ISO}}", "font_path": "...", "color": "#242424" },
    "right_bottom":{ "processor_name": "rich_text", "text": "{{exif.DateTimeOriginal}}", "color": "#242424" },
    "right_logo":  "{{auto_logo()}}",          // Jinja2 函数：按相机品牌自动选 Logo
    "delimiter_color": "#D8D8D6",
    "right_alignment": "left",
    "color": "white",
    "processor_name": "watermark"
  }
]
```

要点：
- 模板 = **处理器节点数组**，每个节点是「定位键（9 宫格槽位）→ 内容生成器 + 样式」+ 「顶层 processor_name 指定合成方式」
- 文本内容由 Jinja2 渲染，可引用任意 EXIF 字段，支持 `default()` / `replace()` 过滤器
- `auto_logo()` 是自定义 Jinja2 全局函数（core/jinja2renders.py）
- 内置 7 个模板：standard1 / standard2 / nikon_blur / blur / normal1 / normal2 / center_logo

### 2.4 常用 EXIF 字段（模板中实际引用）

`CameraModelName, Make, LensModel, FocalLengthIn35mmFormat, FNumber/AperatureValue, ShutterSpeed/ShutterSpeedValue, ISO, DateTimeOriginal/CreateDate/DigitalCreationDate...`，以及文件夹名（normal2 模板的"文件夹名+拍摄时间"）。

### 2.5 Web UI（templates/index.html，1247 行原生 JS）

- 布局：Tailwind 风格 12 列三栏（配置 3 / 预览 6 / 处理 3），玻璃拟态（backdrop-blur + rounded-2xl + 渐变背景 slate-50→slate-100）
- 功能：输入/输出目录树浏览（treeNode 递归渲染）、文件多选、模板选择与编辑、质量/覆盖开关、实时日志（SSE 流式）、进度条、图片预览灯箱
- 无前端框架、无构建步骤，服务端 Jinja2 注入 title/version

### 2.6 运行/分发

- `uv` 管理依赖（Pillow、Flask、Jinja2、pillow-heif 等）
- Windows：PyInstaller 打包单 exe；macOS：pkg + AppleScript 启动脚本
- 首次启动 `init.sh` 释放字体/Logo/模板资源到 `config/`
- 内嵌字体：阿里巴巴普惠体（Light/Bold）+ Roboto（4 字重），**注意确认字体的再分发许可**

## 3. 跨平台移植挑战（重构版必须解决）

| # | 挑战 | 原实现 | 重构策略方向 |
| --- | --- | --- | --- |
| 1 | exiftool 依赖（GPL，且无移动端二进制） | 内嵌 Perl 可执行 | 换纯语言实现的 EXIF 解析库（各候选生态均有），注意 EXIF 字段名与 exiftool 输出的兼容映射 |
| 2 | 五端全覆盖（Win/Linux/macOS/Android/iOS） | 仅桌面（PyInstaller） | 选型核心约束，见设计方案 |
| 3 | 图像处理性能（模糊/渐变/合成） | Pillow + numpy | 需要原生/GPU 加速路径或足够快的纯库实现 |
| 4 | 移动端无"文件夹"概念 | input/output folder | 相册选取（Photo Picker / PHPicker）+ 沙盒导出 + 系统分享 |
| 5 | 字体加载与再分发 | 内嵌 OTF/TTF | 打包内嵌（确认阿里巴巴普惠体/Roboto 许允许分发）+ 支持用户自定义字体 |
| 6 | HEIC 支持 | pillow-heif | 移动端系统解码可用；桌面端需编解码库 |
| 7 | 模板生态兼容 | JSON + Jinja2 | 保留模板 JSON 结构与变量语义，Jinja2 语法需在目标语言中模拟或子集实现 |
| 8 | 长任务批处理与进度 | 线程池 + SSE | 移动端需后台任务/生命周期处理（前台服务/后台任务守护） |

## 4. 对 semi-utils-x 的需求映射（设计输入）

**P0（复刻基线）**
- 图片选取（桌面：文件夹/文件；移动端：相册多选）
- EXIF 读取（纯实现，兼容 exiftool 字段名）+ 品牌 Logo 自动匹配（内嵌品牌映射表）
- 模板引擎：9 宫格水印布局 + 变量渲染 + 7 个内置模板等价复刻
- 图像处理：blur / margin(ratio) / rounded_corner / shadow / watermark / rich_text / multi_rich_text / solid_color / gradient_color / image / crop / alignment / concat / trim / resize / watermark_with_timestamp
- 输出：质量压缩、覆盖开关、输出位置（桌面目录 / 移动端相册或分享）
- 批量处理 + 实时进度

**P1（可视化增强）**
- 所见即所得模板编辑器（原版仅 JSON 文本编辑）
- 水印实时预览
- 模板导入/导出/分享

**P2（可选）**
- 自定义 Logo/字体管理
- 更多品牌 Logo、EXIF 变量
- 多语言

## 5. 原项目截图（README 提供的模板效果）

| 模板 | 效果 |
| --- | --- |
| standard1 | 经典 EXIF 水印：相机型号+镜头+焦距/光圈/快门/ISO+时间+品牌 Logo |
| standard2 | standard1 + 圆角/阴影/留白（社交分享样式） |
| nikon_blur | 模糊背景条 + 红色 Z 高亮 |
| blur | 模糊背景条 + 垂直居中参数 |
| normal1 | 右下角极简参数 |
| normal2 | 文件夹名+时间（橙色） |
| center_logo | 中心大 Logo + 环绕文字 |
