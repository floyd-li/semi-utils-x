# 03 · 模板 Schema 兼容规范

> 对应决策记录：[`adr/ADR-003-template-compat.md`](adr/ADR-003-template-compat.md)
> 目标：**原版 JSON 导入即用；我们导出的 JSON 原版可读**；可视化编辑器只覆盖「水印条族」，其余模板以高级模式（JSON）兼容运行。

## 1. 兼容原则

1. **数据模型不变**：模板 = 处理器节点数组；节点 = `processor_name` + 参数；参数字符串可含 `{{ 表达式 }}`。
2. **求值时机不变**：整个模板文本先完成全部 `{{ }}` 求值，得到合法 JSON，再 `json.loads`；`select` / `offsets` / `offset` / `weights` 因此是"求值后再解析一次的 JSON 字符串"（导入校验时含 `{{` 的值跳过静态检查，W1 实测修正）。渲染会去掉模板文本末尾单个换行（对齐 Jinja `keep_trailing_newline=false`，S5 实测）。
3. **数值由处理器强制转换**：`getint` / `getenum` / `getcolor` 对字符串宽容（`"83"` → 83）。
4. **扩展走 `x` 命名空间**：节点与顶层均可含 `"x": {...}`，原版忽略未知键；我们导出时把编辑器状态、版本、显示名放在 `x` 中。
5. **安全优先**：表达式求值器不是 Jinja，不提供模板继承、宏、任意 Python 方法；仅支持 §3 文法。

## 2. 文件结构

```jsonc
[
  {
    "processor_name": "rounded_corner",     // 必填，17 个之一
    "border_radius": "{{vh(1)}}",           // 长度参数，预览时乘 scale
    "x": { "note": "编辑器生成" }            // 可选扩展
  },
  { "processor_name": "watermark", "...": "..." }
]
```

| 规则 | 说明 |
| --- | --- |
| 顶层 | JSON 数组，≥ 1 个节点，≤ 50 |
| 节点 | 对象；`processor_name` 必填且在注册表内；`select` 可选（merger 或任意节点显式选缓冲） |
| 参数值类型 | 字符串（可含表达式）/ 数字 / 布尔 / 数组 / 对象（槽位为子节点对象） |
| 颜色 | 名称（`black`/`white`/`red`/…）· 十六进制 `#RGB`/`#RRGGBB`/`#RRGGBBAA` · 元组字符串 `(232,141,52)` 或 `232,141,52` |
| 枚举 | 大小写不敏感，可按名或按值（`Alignment`: `start|center|end`，别名 `top|middle|bottom|left|right`；`Direction`: `horizontal|vertical|diagonal|radial`；`InterpolateMethod`: `linear|ease_in|ease_out|ease_in_out`） |
| 路径参数 | `font_path` 相对路径解析到应用字体目录或用户字体目录；Logo 路径同理；拒绝绝对路径与 `..` |

## 3. 表达式子集（`ExpressionEvaluator`）

### 3.1 变量与函数

| 名称 | 类型 | 说明 |
| --- | --- | --- |
| `exif` | Map | exiftool 键名的拍摄信息（§3.4） |
| `file_path` | string | 输入文件绝对路径 |
| `file_dir` | string | 输入文件所在目录 |
| `file_name` | string | 文件名（含扩展名；**本产品扩展**，原版无） |
| `vw(p)` / `vh(p)` | 函数 | 图宽 / 图高的百分比 → 整数像素（基于 `exif.ImageWidth/ImageHeight`，与原版一致） |
| `auto_logo(brand?)` | 函数 | 按 `brand`（默认 `exif.Make`）小写子串匹配 Logo 资源名；无匹配返回 `None`（渲染为空，槽位留空） |

> S5 实测：原版在构建求值上下文前就把 `file_path`/`file_dir` 中的 `\` 归一化为 `/`（`app.py:198-200`），否则含反斜杠的路径会渲染出非法 JSON（`json.loads` 失败）。本产品求值器入口需做同样归一化（2026-12-10）。

### 3.2 文法（EBNF）

```
expr         := or_expr
or_expr      := postfix_expr ( "or" postfix_expr )*          // 返回第一个真值操作数（Jinja 语义）
postfix_expr := primary { "." method "(" [expr {"," expr}] ")"
                      | "[" ["-"] INT "]"                      // 索引（支持负数）
                      | "[" [INT] ":" [INT] "]"                // 切片
                      | "|" filter ["(" [expr {"," expr}] ")"] }
primary      := STRING | INT | FLOAT | "true" | "false" | "none"
             | "(" expr ")" | "[" [expr {"," expr}] "]"
             | IDENT "(" [expr {"," expr}] ")"                 // 函数调用（白名单）
             | IDENT { "." IDENT }                             // 变量路径（exif.Field）
method       := replace | split | rsplit | partition | strip | lstrip | rstrip
             | lower | upper | startswith | endswith | title
filter       := default | replace | min | max | upper | lower | trim | length
             | join | first | last | int | float | string | list
```

### 3.3 语义规则（与 Jinja2 对齐的关键点）

| 规则 | 说明 | 示例 |
| --- | --- | --- |
| `default` 仅对**未定义**生效 | 空字符串、`0` 不触发 `default`（除非第二参 `true`） | `exif.LensModel|default('-')` 且 LensModel=`""` → `""` |
| 过滤器优先级高于 `or` | `exif.A or exif.B|default('-')` ≡ `exif.A or (exif.B|default('-'))` | — |
| 未定义渲染为空串 | `{{exif.Missing}}` → `""`；`{{exif.Missing|default('-')}}` → `"-"` |
| 字符串化过滤器先转空串 | `replace`/`upper`/`trim` 等过滤器把未定义值按 `""` 处理，随后的 `default` 不再触发（S5 实测） | `{{exif.X|replace(' ','')|default('-')}}`，X 缺失 → `""` | — |
| 真值规则按 Python | `""`、`0`、`None`、`[]` 为假 | — |
| 数字格式 | 整数渲染无小数点；浮点按最短表示 | `vh(4)` → `"83"` |
| 字符串方法 | `partition(sep)` → 三元组 `[前, 分隔, 后]`；`split(sep)` → 列表 | `(exif.CameraModelName|default('')).partition('Z')[1]` |
| 列表字面量 + `min` | `{{[vh(2), vw(2)]|min}}` | — |
| 无副作用 | 无 I/O、无循环、无对象构造；嵌套深度 ≤ 32，表达式长度 ≤ 1,024（求值器强制 + 导入校验预检，S7 实测） | — |
| 单遍求值（防注入） | 求值结果与 EXIF 值中出现的 `{{ }}` 作为字面文本，不二次求值 | exif.Make=`{{file_path}}` → 输出字面 `{{file_path}}`（S7 实测） |
| 错误带位置 | 语法错误 / 未知函数 / 未知过滤器 / 类型错误 → `TemplateError(node, slot, offset, message)` | — |

### 3.4 常用 EXIF 字段（exiftool 键名）

| 键 | 来源（JPEG EXIF/TIFF 标签） | 归一化说明 |
| --- | --- | --- |
| `Make` / `Model` / `CameraModelName` | 0x010F / 0x0110 | exiftool 的 `CameraModelName` 为美化后的 Model（去厂商前缀）；本产品：优先平台提供的友好名，否则等于 `Model` |
| `LensModel` / `LensInfo` / `LensID` | 0xA434 / 0xA432（或 MakerNote） | 无则 `default('-')` |
| `FocalLength` / `FocalLengthIn35mmFormat` | 0x920A / 0xA405 | 无 0xA405 时计算：`FocalLength × 36 / 传感器宽(mm)`，传感器宽由 `FocalPlaneXResolution × PixelXDimension` 推算（注意 `FocalPlaneResolutionUnit`） |
| `FNumber` / `AperatureValue`（原版拼写） | 0x829D / 0x9202 | `AperatureValue` 为光圈值（exiftool 导出为 `n/n`，原版直接渲染）；本产品渲染为 `f/N.N` 风格的纯数字 `N.N`，与原版模板 `f/{{...}}` 拼接一致 |
| `ShutterSpeed` / `ShutterSpeedValue` | 0x9201 / 0x9203 | `ShutterSpeed` 渲染为 `1/N`；`ShutterSpeedValue` 为 APEX 值 |
| `ISO` | 0x8827（或 0x14Exxxx） | 整数 |
| `DateTimeOriginal` / `CreateDate` / `ModifyDate` | 0x9003 / 0x9004 / 0x0132 | 保持 `YYYY:MM:DD HH:MM:SS`（模板 `[:16]` 取到分钟） |
| `ImageWidth` / `ImageHeight` | 0x0100 / 0x0101（IFD0）或 0xA002/0x003（ExifIFD） | 原始像素尺寸（**不含**方向修正），供 `vw/vh` 使用；实测：三星写 0x0100，尼康/索尼写 0xA002，iPhone/富士/DJI 两者皆无 → 从 JPEG SOF 解析兑底（exiftool [File] 组语义，S4 实测） |
| `Orientation` | 0x0112 | 用于加载时 `exif_transpose` 等价旋转 |
| `ExposureProgram`、`ExposureCompensation`、`MeteringMode`、`WhiteBalance` | — | 预留（原模板未用，编辑器变量面板可列出） |

## 4. 处理器参考（17 个，参数 / 默认值 / 语义）

> 默认值以原版代码为准（`processor/*.py`）；长度类参数在预览时乘 `scale`。

### 4.1 Generators

| 处理器 | 参数（默认） | 语义 |
| --- | --- | --- |
| `solid_color` | `width`、`height`、`color` | 生成纯色画布，**替换**缓冲区为 `[新图]` |
| `gradient_color` | `width`、`height`、`start_color`、`end_color`、`direction`（horizontal）、`interpolate_method`（linear） | 渐变画布；easing：linear / ease_in / ease_out / ease_in_out |
| `rich_text` | `text`、`font_path`（null → 回退字体）、`height`（100）、`is_bold`（false）、`color`（black）、`trim`（false） | 以基础字号排版 → 按 `trim` 裁切 → 缩放到 `height`（粗体 ×1.13）；空文本用单个空格占位 |
| `multi_rich_text` | `text_segments[]`（每段同 `rich_text` 参数）、`text_alignment`、`text_spacing`、`height`（100） | 每段按 `height` 生成后横向 `concat`（`alignment=text_alignment`，`spacing=text_spacing`） |
| `image` | `path`（字符串或列表） | 加载图片到缓冲区（Logo、外链图） |

### 4.2 Filters

| 处理器 | 参数（默认） | 语义 |
| --- | --- | --- |
| `blur` | `blur_radius`（5） | 对缓冲区每张图高斯模糊 |
| `resize` | `width`+`height` 或 `scale` | LANCZOS 等价：本产品用解码级缩放 / 高质量采样 |
| `crop` | `width`（0=原宽）、`height`（0=原高）、`offset` `[x,y]`（JSON 字符串） | 默认居中裁剪，偏移后夹取到边界 |
| `trim` | `trim_left/right/top/bottom`（true） | 裁除四周"背景色"（取自图像角落采样）到前景 bbox |
| `margin` | `left_margin`/`right_margin`/`top_margin`/`bottom_margin`（0）、`margin_color`（white） | 四周留白 |
| `margin_with_ratio` | `ratio`（`"w:h"`，缺省取 EXIF 宽高比）、`margin_color`（white） | 把图补成目标宽高比（居中），内部委托 `margin` |
| `rounded_corner` | `border_radius`（10） | CSS 风格圆角，角落透明 |
| `shadow` | `shadow_radius`（30）、`shadow_color`（black） | 四周扩展 `2×radius` 后绘制模糊阴影 |
| `watermark` | `color`（white）、`delimiter_color`（black）、`delimiter_width`（0.3% 图宽）、`left_margin`/`right_margin`/`top_margin`（0）、`bottom_margin`（12% 图高 = 条高）、`middle_spacing`（5% 条高）、`right_alignment`（end）；槽位：`left_top`/`left_bottom`/`right_top`/`right_bottom`（子节点，`height` 默认 30% 条高）、`left_logo`/`right_logo`/`center_logo`（路径表达式）、`center_logo_height` | 新建画布（`color`）贴主图，底部条内：左组 = 左 Logo（条高方形）+ 间距（2% 画布宽）+ 左文本块；右组 = 右文本块（按 `right_alignment`）+ 分隔线（高 1.1×元素高）+ 右 Logo（元素高）；中央 Logo 居中 |
| `watermark_with_timestamp` | `text_segments[]`、`height`（2% 图高） | 右下角（右边界 93% 宽、顶 95% 高）贴多段文本 |

### 4.3 Mergers

| 处理器 | 参数（默认） | 语义 |
| --- | --- | --- |
| `alignment` | `horizontal_alignment`（center）、`vertical_alignment`（center）、`background`（透明）、`offsets`（`[]`）、`weights`（`[]`，用于重排/加权） | 在最大宽高画布上按对齐叠放全部缓冲图 |
| `concat` | `direction`（horizontal）、`alignment`（end/bottom）、`spacing`（10）、`background`（透明） | 按方向拼接；`diagonal`/`radial` 为扇形/径向布局（原版实现以角度均匀分布） |

### 4.4 缓冲区选择与输出

- `select`：节点级参数，JSON 数组字符串，如 `"[2,3,4]"`，引用 `all_buffer` 下标（0 = 输入图，k = 第 k 个节点的输出）。
- 非 merger 且无 `select`：继承上一节点输出；merger 且无 `select`：收集自上一个 merger 之后的全部输出。
- 最终输出 = 最后节点缓冲区第 0 张；导出前若含透明通道，与"底色"（默认白，可配）合成后转 RGB。

## 5. `x` 扩展命名空间（本产品）

```jsonc
{
  "processor_name": "watermark",
  "...": "...",
  "x": {
    "generated_by": "semi-utils-x/1.0",      // 生成器版本
    "editor": {                               // 可视化编辑器状态（§6）
      "bar_background": "blur",               // solid | blur
      "frame": { "ratio": "3:4", "corner": 1.0, "shadow": 1.0 }
    }
  }
}
```

顶层亦可为数组包一层对象 `{"x": {...}, "nodes": [...]}`？**否** —— 为兼容原版，顶层必须保持数组；模板元数据（名称/作者/描述）放在伴随文件 `templates/index.json`，而非模板文件内。

## 6. 可视化编辑器模型 ↔ JSON 映射

编辑器编辑 `WatermarkTemplate`（类型化），保存时生成**规范节点链**：

```
[ margin_with_ratio? ] → [ rounded_corner? ] → [ shadow? ] → [ blur(背景条)? ] → watermark
```

| 编辑器字段 | 生成的节点 / 参数 | 说明 |
| --- | --- | --- |
| 画面 · 输出比例 | `margin_with_ratio.ratio = "3:4"`，`margin_color` | 关闭则不生成 |
| 画面 · 圆角 | `rounded_corner.border_radius = "{{vh(R)}}"` | R 为图高百分比 |
| 画面 · 阴影 | `shadow.shadow_radius = "{{vh(S)}}"`，`shadow_color` | S = 0 不生成 |
| 条 · 背景 = 模糊 | 前置节点 `{"processor_name":"blur","blur_radius":"{{vh(B)}}","buffer_path":["{{file_path}}"]}` + `watermark` 以模糊图为底并叠加原照片区域 | 复刻 `blur.json` 思路；实现细节见 02 §4.2 |
| 条 · 背景 = 纯色 | `watermark.color` | — |
| 条 · 高度 / 边距 | `bottom_margin = "{{vh(H)}}"`、`left/right/top_margin` | H 为百分比 |
| 条 · 右侧对齐 | `right_alignment` | start / center / end |
| 条 · 分隔线 | `delimiter_color`、`delimiter_width = "{{vw(W)}}"` | 关闭 → `delimiter_width = 0` |
| 文本槽 ×4 | 子节点 `rich_text`（单段）或 `multi_rich_text`（多段）：`text`、`font_path`、`height = "{{vh(h)}}"`（相对条高换算）、`color`、`is_bold`、`trim` | 变量以 `{{exif.X|default('-')}}` 形式插入 |
| Logo 槽 ×3 | `left_logo` / `right_logo` / `center_logo` = `"{{auto_logo()}}"` 或用户 Logo 相对路径；空槽省略键 | `center_logo_height` 可选 |

- 字体选择输出 `font_path` 为**相对路径**（`fonts/<family>/<file>.ttf`）；用户字体放用户目录同名相对路径。
- 编辑器"高级"入口：查看/复制 JSON；导入 JSON 替换当前模板（经 `Validator`）。
- 非"水印条族"模板（`center_logo`、`normal1`、`normal2`、`nikon_blur` 的分区着色）在编辑器中标记为「高级模板」：可预览、可用、可导出，但仅提供参数面板（高度、颜色、留白）而不提供槽位编辑。

## 7. 导入校验（`Validator`）

| 规则 | 失败处理 |
| --- | --- |
| JSON 可解析；顶层数组；1–50 节点 | 拒绝，报告行/列 |
| 每节点 `processor_name` ∈ 17 个注册名 | 拒绝，报告节点索引与名称 |
| `JSON Schema`（`assets/schema/template.schema.json`）结构校验：参数类型、槽位子节点结构、`text_segments` 形状 | 拒绝并定位 |
| 表达式静态检查：语法可解析、函数/过滤器在白名单 | 警告（渲染时再报） |
| 路径参数：仅相对路径、无 `..`、解析后位于资源/用户目录内 | 拒绝该参数并置空（槽位留空） |
| 限额：文本 ≤ 2,000 字符；`text_segments` ≤ 32 段；`select` 下标在合法范围 | 拒绝 |
| 二次解析字段：含 `{{` 的值跳过静态检查（求值后保障）；`select` 为非负整数列表（负索引拒绝）；`weights`/`offset`/`offsets` 为数字（允许负值，原版实测使用） | 拒绝非法 JSON/非数字 |
| 颜色可解析（名称/十六进制/元组） | 渲染时报 `TemplateError` |
| 字体不存在 | 警告 + 回退字体（别名表 → Noto Sans SC） |

## 8. 内置模板（直接复用原版 7 个）

| 文件（ASCII ID） | 原文件名 | 显示名（zh/en） | 编辑器支持 |
| --- | --- | --- | --- |
| `standard1` | 标准水印.json | 经典 EXIF / Classic EXIF | 完整 |
| `standard2` | 标准水印2.json | 圆角留白 / Rounded Frame | 完整 |
| `nikon_blur` | 尼康专用背景模糊.json | 尼康风格 / Nikon Blur | 高级（分区着色） |
| `blur` | 背景模糊.json | 模糊背景 / Blur Bar | 完整（条背景=模糊） |
| `normal1` | 右下角参数.json | 极简参数 / Minimal | 高级 |
| `normal2` | 文件夹名+右下角参数.json | 文件夹+时间 / Folder + Time | 高级 |
| `center_logo` | logo居中.json | 居中 Logo / Center Logo | 高级 |

元数据表 `assets/templates/index.json`：`{ id, file, name: {zh, en}, tags[], editorSupport: full|advanced }`。

## 9. 示例：编辑器导出的模板（圆角留白 + 模糊条 + 两段式机型）

```jsonc
[
  { "processor_name": "margin_with_ratio", "ratio": "3:4", "margin_color": "white" },
  { "processor_name": "rounded_corner", "border_radius": "{{vh(1.5)}}" },
  { "processor_name": "shadow", "shadow_radius": "{{vh(1.2)}}", "shadow_color": "black" },
  {
    "processor_name": "blur", "blur_radius": "{{vh(3)}}", "buffer_path": ["{{file_path}}"]
  },
  {
    "processor_name": "watermark",
    "color": "transparent",
    "bottom_margin": "{{vh(14)}}",
    "left_top": {
      "processor_name": "multi_rich_text",
      "height": "{{vh(2.4)}}",
      "text_segments": [
        { "text": "{{ exif.CameraModelName|default('-')|replace('_', ' ') }}", "font_path": "fonts/Inter/Inter-Bold.otf", "is_bold": true, "color": "white" }
      ]
    },
    "left_bottom": { "processor_name": "rich_text", "text": "{{ exif.LensModel|default('-') }}", "font_path": "fonts/NotoSansSC/NotoSansSC-Regular.otf", "height": "{{vh(1.8)}}", "color": "#D4D4D8" },
    "right_top": { "processor_name": "rich_text", "text": "{{exif.FocalLengthIn35mmFormat|default('-')}}mm f/{{exif.FNumber|default('-')}} {{exif.ShutterSpeed|default('-')}}s ISO{{exif.ISO|default('0')}}", "font_path": "fonts/Inter/Inter-Medium.otf", "height": "{{vh(1.8)}}", "color": "#D4D4D8" },
    "right_bottom": { "processor_name": "rich_text", "text": "{{(exif.DateTimeOriginal or exif.CreateDate|default(''))[:16]|replace(':', '-')}}", "font_path": "fonts/Inter/Inter-Regular.otf", "height": "{{vh(1.6)}}", "color": "#A1A1AA" },
    "right_logo": "{{auto_logo()}}",
    "delimiter_color": "#52525B",
    "delimiter_width": "{{vw(0.2)}}",
    "right_alignment": "end",
    "x": { "generated_by": "semi-utils-x/1.0", "editor": { "bar_background": "blur", "frame": { "ratio": "3:4", "corner": 1.5, "shadow": 1.2 } } }
  }
]
```

> 注：`color: "transparent"` 为本产品对 `watermark.color` 的扩展取值（原版 `_parse_color` 不接受该名称，原版加载此模板会在该节点报错）；若需原版可读，请改用 `"#FFFFFF00"`。导出对话框提供「严格兼容原版」开关。

## 10. 测试夹具

- `fixtures/templates/original/*.json`：原版 7 模板原样副本（Apache-2.0，NOTICE 署名）。
- `fixtures/expressions.yaml`：从原版模板抽取的全部表达式 + 期望输出（给定 `exif` 样例）。
- `fixtures/images/*.jpg`：Pillow 生成的带 EXIF 合成图（7 品牌）+ 真机样片（私有）。
- `fixtures/expected/*.png`：原版 Python 输出的对照图（CI 可选 job 刷新）。
