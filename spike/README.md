# Spike · M0 验证代码

> 结论回填 `docs/design/01-tech-stack.md` §3.4/§5 与对应 ADR；本目录代码不进 `lib/`。
> 环境：Flutter 3.50.2 / Dart 3.14.2（FVM 锁定，见根 `.fvmrc`）· Windows 11 · i5-12400 · 32GB

## 状态总览

| ID | 验证项 | 状态 | 证据 |
| --- | --- | --- | --- |
| S1 | dart:ui 渲染 12MP 性能 | ⏸ 待 Visual Studio（Windows 桌面构建） | — |
| S2 | `package:image` JPEG 编码 | ✅ **通过**（2026-12-10） | 见下 |
| S3 | HEIC 平台解码 | ⏸ 待 Android/iOS 环境 | — |
| S4 | EXIF 覆盖（7 品牌样片） | ⏸ 待样片 | — |
| S5 | 模板兼容（原版 7 模板） | ✅ **通过**（2026-12-10） | 见下 |
| S6 | 依赖健康 | 🟡 部分（`image` ✅、`exif` ⚠️ 维护停滞，见下） | — |
| S3 | HEIC 解码 | 🟡 **部分通过**（2026-12-10：Android 37 ✓ + Win host ✓；iOS/API26/Linux 待） | 见下 |
| S4 | EXIF 覆盖（7 品牌样片） | ✅ **通过**（2026-12-10，72/72） | 见下 |
| S7 | 安全面（导入校验） | ✅ **通过**（2026-12-10，33/33） | 见下 |

## S2 · JPEG 编码（`bin/s2_jpeg_encode.dart`）

口径：12MP（4000×3000）rawRgba → `Image.fromBytes` → `JpegEncoder`；3 轮取中位。

```bash
fvm dart run bin/s2_jpeg_encode.dart 1        # JIT 冒烟
fvm dart compile exe bin/s2_jpeg_encode.dart -o build/s2_jpeg_encode.exe
./build/s2_jpeg_encode.exe 3                  # AOT 正式测量
```

### AOT 结果（i5-12400，2026-12-10）

| 内容 | 配置 | 中位耗时 | 输出大小 | 预算判定 |
| --- | --- | --- | --- | --- |
| photo 类 | q90 + 4:2:0 | **523ms** | 612KB | ≤ 3s ✅（17%） |
| photo 类 | q90 + 4:4:4 | 937ms | 949KB | ✅ |
| photo 类 | q95 + 4:4:4 | 989ms | 2.07MB | ✅ |
| 纯噪声（最坏） | q90 + 4:2:0 | **1087ms** | 10.8MB | ✅（36%） |
| 纯噪声（最坏） | q95 + 4:4:4（最贵） | 1827ms | 29MB | ✅（61%） |
| — | wrap rawRgba→Image | 14–22ms | — | 忽略不计 |

- **4:2:0 色度抽样**：`encode(image, chroma: JpegChroma.yuv420)` 支持；输出 SOF 实测 Y=2x2、Cb/Cr=1x1（真 4:2:0，与原版 Pillow 默认一致）。
- **A5（Isolate.run）**：photo 651ms / noise 1052ms，与主 isolate 相当，纯 Dart 无 dart:ui 依赖 ✅。
- JIT 与 AOT 差异小（photo q90/420：560ms vs 523ms）。

### 结论

- **A1 成立**（桌面）：最坏配置 1827ms ≤ 3s；典型导出（q90/4:2:0）523ms。**原生编码通道预案不启用**，保留为移动端超预算时的后备。
- **A5 成立**：编码放 `Isolate.run` 不阻塞 UI（对应 01 §3.3 渲染串行代价的缓解方案）。
- 建议默认导出配置：**q90 + JpegChroma.yuv420**（体积 612KB vs 4:4:4 的 949KB）。

## S5 · 模板兼容（`lib/src/s5_evaluator.dart` + `bin/s5_template_compat.dart` + `python/`）

三层验证（口径：求值器解析 7/7 + 渲染等价 + 导出 JSON 原版可执行）：

```bash
# ① 原版 Jinja2 真值（7 模板 × 3 夹具 = 21 组）
spike/.venv/Scripts/python spike/python/s5_ground_truth.py
# ② Dart 子集求值器对比（逐字节文本 + JSON 深度）
fvm dart run bin/s5_template_compat.dart
# ③ 回灌：Dart 导出 JSON（含 x 扩展键）→ 原版 start_process
PYTHONUTF8=1 spike/.venv/Scripts/python spike/python/s5_roundtrip.py
```

### 结果（2026-12-10）

| 验证层 | 结果 |
| --- | --- |
| ② 渲染等价 | **21/21 PASS**：渲染文本与原版 Jinja2 **逐字节一致**；解析后 JSON 深度相等（含类型） |
| ③ 回灌 | **7/7 OK**：logo居中 1232×896 / 右下角参数 1200×800 / 尼康背景模糊 1620×1080 / 文件夹名 1200×800 / 标准水印2 1800×1460 / 标准水印 1200×896 / 背景模糊 1620×1080，均有效 JPEG，尺寸符合处理器语义 |

夹具：nikon_full（真实测试图路径 + 1200×800）/ sony_sparse（字段缺失 + CJK 目录）/ apple_phone（Aper 优先 + CreateDate 回退），共覆盖 63 个表达式。

### 语义发现（已回填 `03-template-schema.md`）

1. **路径归一化**：原版在构建求值上下文前就把 `file_path`/`file_dir` 的 `\` 换成 `/`（`app.py:198-200`），否则含反斜杠路径会渲染出非法 JSON（`json.loads` 直接失败）。
2. **字符串化过滤器对未定义值**：`replace`/`upper`/`trim` 等先把 Undefined 变 `''`，随后的 `default` 不再触发（`{{exif.X|replace(' ','')|default('-')}}`，X 缺失 → `''`）。
3. **keep_trailing_newline=false**：Jinja 渲染会去掉模板末尾单个换行，求值器需对齐。
4. **列表渲染为 Python repr**：`offsets` 表达式产出 `[[0, 0], [153, 153]]`（`, ` 分隔）。
5. **原版缺陷（非模板问题）**：中文 Windows 上原版 `configparser` 用 GBK 读 UTF-8 的 `config.ini`（内含中文模板名）→ 导出图片时崩溃；需 `PYTHONUTF8=1` 绕过。本产品不使用 configparser，无此问题。

求值器实现：词法 + 递归下降（03 §3.2 EBNF）+ 求值三段；函数/方法/过滤器白名单；无 I/O、无 eval。`dart analyze` 零告警。

## S3 · HEIC 解码（`flutter_heic/` · integration_test + host test）

```bash
# 设备端（Android API 37 · OPPO PKT110 · Android 17）
cd spike/flutter_heic && fvm flutter test -d 3B157Q0009200000 integration_test/heic_test.dart
# host 端（Windows 行为记录，flutter_tester）
fvm flutter test test/heic_host_test.dart
```

样片：iPhone×2 / Android 拍摄 / 合成各一（GitHub `ianare/exif-samples`，`heic_assets/`）+ 1×1 PNG 对照（排除解码器整体故障的假阴性）。

| 平台 | 结果 | 判定 |
| --- | --- | --- |
| Android API 37（OPPO PKT110） | **4/4 解码成功**（2566×3313 / 3024×4032 / 3456×4608 / 640×426） | A2 Android 部分 ✓，`heic_channel` 维持按需兜底 |
| Windows host（Win11 26H2 + 系统 HEVC） | **意外可解**（flutter_tester） | A2 Win 部分修正：「尽力解码、失败降级」；像素可解 ≠ EXIF 可读（HEIC EXIF 仍 P1/WIC） |
| iOS / macOS / Android API 26 / Linux | 未测（无环境） | iOS 留 M3；Windows 桌面 app 待 S1 复核 |

### 环境与坑（W0 直接受益）

- Android SDK：`D:\SDK`（cmdline-tools + platforms;android-36 + build-tools 36.0.0，已装）；JDK 21 LTS（Temurin `D:\tools\jdk-21.0.13.1+2`）→ **JDK 25 会让 Gradle 9.5 守护进程 native 崩溃**，Android 构建用项目级 `gradle.properties` 的 `org.gradle.java.home` 锁 JDK 21。
- `HTTP_PROXY` 未设 `NO_PROXY` → flutter test 本地 WebSocket 被代理拦（`WebSocketException: Invalid WebSocket upgrade`），设 `NO_PROXY=localhost,127.0.0.1,::1`。
- 首次构建 ~600s（Gradle 9.5 分发 + NDK r28c + AGP 9.3.1 依赖，含 8G→1.5G 内存调整以适应本机 commit 紧张）。

## S4 · EXIF 覆盖（`bin/s4_exif_coverage.dart` + `python/s4_fetch_samples.py` + `python/s4_exiftool_gt.py`）

**样片**：7 品牌真实原图（Wikimedia Commons，许可与署名在 `fixtures/exif_samples/manifest.json`）：
Canon EOS R6 / Nikon Z 6 / Sony ILCE-7M3 / Fujifilm X-T4 / DJI FC6310 (Phantom 4 Pro) / iPhone 15 / Samsung Galaxy S23 Ultra。

**真值**：从 exiftool.org 下载**真 exiftool 13.67**（`tools/exiftool/`），按原版 app.py 同款调用
`exiftool -d '%Y-%m-%d %H:%M:%S%3f%z' -j` 生成（`fixtures/exif_samples/exiftool_gt.json`）。

```bash
fvm dart run bin/s4_exif_coverage.dart
# 源中存在字段数 72 | package:exif 读取率 72/72 | 格式化一致率 72/72
```

### 判定

- **A3 成立**：关键字段（Make/Model/LensModel/Focal35/FNumber/ExposureTime/ShutterSpeed/ISO/DateTimeOriginal/ImageWidth×2）读取率 **100%**；exiftool PrintConv 语义复刻一致率 **100%**（FNumber→`2.8`、快门→`1/125`、Focal35→`35 mm`、日期→`-d` 重格式化）。
- 触发 ADR-004 撤销条件？**否**——但 W2 ExifNormalizer 必须落实下列 7 项实测发现。

### W2 落地要求（实测发现，已回填 01/03/ADR-004）

1. **键名映射 4 处差异**：`FocalLengthIn35mmFormat`↔`FocalLengthIn35mmFilm`、`ExifImageHeight`↔`ExifImageLength`、`CreateDate`↔`DateTimeDigitized`、`ShutterSpeed`↔`ShutterSpeedValue`。
2. **三星尺寸怪癖**：主图尺寸在 IFD0/ExifIFD 的 `0x0100`（键 `ImageWidth`），`0xA002` 只在缩略图 IFD（package:exif 已用 `Thumbnail ` 前缀隔离）。
3. **iPhone/富士/DJI 无任何 EXIF 尺寸标签**：exiftool 的 `ImageWidth` 从 JPEG SOF（[File] 组）解析——W2 必须做 **SOF 兜底**（解码器天然提供，已实现 `readJpegSofSize`）。
4. **printable 格式不统一**：`ExposureTime` 已转换（`1/200`）而 `FNumber`/`ApertureValue` 是原始有理数（`71/10`）→ 格式化统一在 Normalizer。
5. **Composite 陷阱**：exiftool 的 `DateTimeOriginal` 可能为 IPTC 派生（首张 canon 样片踩坑：EXIF 日期被剥离、IPTC 日期在）→ 纯 EXIF 解析器读不到，属数据源差异非缺陷（已换正常样片）。
6. **日期时区**：exiftool `-d %z` 输出**运行机器本地时区**（不应用 MakerNotes 的 OffsetTime）→ W2 策略：与 exiftool/原版一致用处理机本地时区。
7. **`package:exif` 维护停滞**（3.3.0，2023-10 后无发布）→ 维持「封装隔离可替换」决策（01 §4）。

## S7 · 安全面（`lib/src/s7_validator.dart` + `bin/s7_security.dart`）

通过标准（06 §2）：**全部被拒绝/降级**。33/33 PASS（2026-12-10）。

```bash
fvm dart run bin/s7_security.dart   # 33 用例全绿，向量导出 fixtures/security/
```

| 攻击面 | 用例数 | 结果 |
| --- | --- | --- |
| 表达式攻击 | 12 | 10 拒绝（经典逃逸/attr/open/range/safe/超长/深嵌套/语句块/溢出/文法外索引）+ 2 降级为空（属性探测、未定义变量，无信息泄露） |
| 值注入 | 2 | EXIF 值中 `{{ }}` **不重解析**（单遍求值），逃逸载荷原样输出 |
| 恶意模板导入 | 16 | 全部拒绝：非数组/空数组/51 节点/未知 processor/4 种路径变体（绝对·盘符·`..`·嵌套穿越）/长文本/select 非法·负索引·混入字符串/>1MB/非 UTF-8 |
| 误杀对照 | 2 | 原版标准水印通过；附 `x` 扩展键不触发（前向兼容） |
| 静态 no-eval | 1 | `lib/` 无 eval / Function.apply / dart:mirrors / noSuchMethod |

### 对照实验：原版风险实证

原版 Jinja2（非沙箱）对 `{{ ''.__class__.__mro__[1].__subclasses__() }}` **会执行**并列出运行时全部类（攻击面侦察）；我们的白名单求值器直接 TemplateError。原场景仅本地自用模板可控，但本产品要导入第三方分享模板（P1），该面必须关闭——ADR-003 自研求值器的核心论据。

### W1 落地要求（S7 定稿）

1. 求值器保持纯函数：`auto_logo` 的 Logo 清单由 **Env 注入**（spike 用 Directory 模拟，生产不得在求值器内做文件 I/O）。
2. 运行时限制与导入校验双重防护：深度 ≤ 32、表达式长度 ≤ 1024（求值器强制 + Validator 预检）。
3. 测试向量已落盘 `fixtures/security/`（16 文件），W1 `Validator` 单测直接复用。

## S6 · 依赖健康（`image` / `exif` 已查，2026-12-10）

| 包 | 版本 | 发布 | 近 12 月 | 许可 | 判定 |
| --- | --- | --- | --- | --- | --- |
| `image` | 4.13.1 | 2026-11-14 | 16 个发布 | MIT（主）+ JPEG 编码器源自 jpgjs（Apache-2.0）| ✅ 活跃；pub.dev 160/160 无安全公告；传递依赖 archive/ffi/meta/path/posix 均为常见基础包 |
| `exif` | 3.3.0 | 2023-10-09 | 0 | 未在 pubspec 声明 | ⚠️ 维护停滞，但 S4 验证功能够用；封装隔离（W2 `ExifReader`）以保可替换 |

> 更正：`docs/design/01-tech-stack.md` §4 表原记 `image` 许可为 Apache-2.0，实际为 **MIT**（已回填更正）。
