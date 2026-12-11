# Daily · 2026-12-10

## [设计阶段] semi-utils-x 设计方案 v1 完成
- **动作**：基于原项目调研撰写完整设计方案（docs/design/ 00–06 + ADR-001~004，共 1,456 行）
- **模型**：glm-5.4（设计）→ 后续 glm-5.3（编码）
- **关键决策**：
  - ADR-001 框架 = Flutter（反选 Tauri 2 / Compose MP / RN+Electron）
  - ADR-002 渲染 = dart:ui Canvas 单渲染器（预览=导出）
  - ADR-003 模板 = 兼容原版 JSON Schema + 自研 Jinja2 子集求值器（无 eval）
  - ADR-004 EXIF/HEIC = 纯 Dart(JPEG/PNG) + 平台通道(HEIC)；Win/Linux HEIC 延后 v1.1
- **修正的调研事实**：处理器实为 17 个（补 `crop`；`image_loader` 注册名为 `image`）
- **未验证项**：A1–A7 + lucide_icons 包 + Wayland 拖放 + Pillow 模糊 σ 映射 → 全部列入 06 §6，由 M0 Spike 验证
- **验证**：相对链接检查无 MISSING；"17 个"计数一致、无 "15 个" 残留
- **待用户**：Q1–Q7（产品名、强调色、HEIC Win/Linux 时机、首发语言、iOS 分发、许可证、保留 EXIF 选项）

## [设计评审] Q1–Q7 拍板（全部按建议）
- **动作**：用户选择「全部按建议」，已回填 7 份文档（设计 README / 00 §1.2,§7 / 02 §9 / 05 §8 / 06 §8 / 根 README / handoff）
- **结论**：Q1 LensMark · Q2 琥珀 + 暗/亮双主题跟随系统 · Q3 Win/Linux HEIC → v1.1 · Q4 zh + en · Q5 TestFlight 为主、无账号则源码构建文档（R9）· Q6 Apache-2.0 · Q7 保留 EXIF → v1.1
- **Q5 解读**：建议原文是二选一，按 R9 缓解措施取「TestFlight 为主路径 + 源码构建文档兜底」
- **遗留到 W0**：包名 `<owner>`、仓库目录是否更名 `lensmark`、创建 `LICENSE`
- **下一步**：M0 Spike S1–S7

## [环境] FVM + Flutter SDK 安装（M0 前置）
- **FVM**：4.3.2 独立包（winget 无此包、本机无 choco）→ `D:\tools\fvm\fvm.exe`，已加入用户 PATH；缓存目录 `fvm config --cache-path D:\tools\fvm-cache`
- **Flutter**：`fvm use 3.50.2 --force --skip-pub-get` → `.fvmrc` 锁 **3.50.2**（2026-12-04 stable，Dart 3.14.2），SDK 在 `D:\tools\fvm-cache\versions\3.50.2`；`fvm flutter --version` 通过
- **坑**：`.fvm/versions/3.50.2` 符号链接创建失败（errno 1314，非管理员需开 Windows 开发者模式）；只影响 IDE 插件，不影响 CLI。开发者模式开启后重跑 `fvm use 3.50.2 --force --skip-setup` 即可补建
- **.gitignore**：新增 `.fvm/`（`.fvmrc` 要提交）
- **flutter doctor 缺项**：① Visual Studio 未装（S1 桌面构建必需，winget 有 `Microsoft.VisualStudio.2022.Community` 17.14.46，需加 `Microsoft.VisualStudio.Workload.NativeDesktop`）；② Android SDK `D:\SDK` 仅有 platform-tools，缺 cmdline-tools/build-tools/platform（S3 需要）；JDK 25.0.2 在 `D:\tools\jdk-25.0.2`（偏新，Gradle/AGP 兼容性待 S3 验证）；③ HTTP_PROXY 已设、NO_PROXY 未设（仅告警）
- **影响**：S2（JPEG 编码）纯 Dart，`dart compile exe` 即可测 AOT，不需 VS；S1 必须 Windows 桌面构建 → 等 VS

## [M0 Spike] S2 JPEG 编码 — 通过（全部指标）
- **动作**：建 `spike/` 独立 Dart 包（pubspec + README）；`image 4.13.1`；写 `bin/s2_jpeg_encode.dart`（12MP、photo/noise 双内容、3 配置、main/Isolate 双模式、SOF0 抽样因子硬验证）
- **结果（AOT, i5-12400）**：q90/4:2:0 中位 photo **523ms** / noise 1087ms；最贵配置 1827ms ≤ 3s；wrap 14–22ms；`Isolate.run` 可用（A5）；`JpegChroma.yuv420` 真 4:2:0（SOF: Y=2x2, Cb/Cr=1x1）
- **判定**：A1 ✅ A5 ✅ → 原生编码预案不启用（保留移动端后备）；建议默认 q90+yuv420
- **S6（image 包）**：MIT（更正 01 §4 表误记 Apache-2.0）+ jpgjs Apache-2.0；近 12 月 16 版；pub.dev 160/160 无公告
- **证据**：`dart analyze` 0 issue；JIT 冒烟 + AOT 3 轮；输出见 spike/README.md
- **回填**：01 §3.4 A1/A5 转「事实」+ 底注更新、§4 JPEG 行、§5 S2 勾选；ADR-002 决策回填（S2 部分）；06 §2 S2 行标通过；spike/README.md 状态总览
- **教训**：一次 edit 里相邻行新增+替换会产生重复行（A5 重复），改完必须 grep 计数复核

## [M0 Spike] S5 模板兼容 — 通过（三层全过）
- **动作**：克隆原版到 spike/upstream；真值 = 原版 core.jinja2renders 渲染 7 模板 × 3 夹具（nikon_full/sony_sparse/apple_phone，63 表达式）；Dart 子集求值器（spike/lib/src/s5_evaluator.dart，词法+递归下降+求值，白名单无 eval）对比；回灌 = dartout JSON + x 键 → 原版 start_process
- **结果**：21/21 渲染文本**逐字节一致** + JSON 深度相等；回灌 **7/7**（输出尺寸符合语义：135% resize→1620×1080、margin_with_ratio→1800×1460 等）；`dart analyze` 零告警
- **语义发现（已回填 03）**：①原版先把 file_path/file_dir 反斜杠归一化（app.py:198-200），否则 JSON 非法；②字符串化过滤器把 Undefined→''，default 不触发；③keep_trailing_newline=false；④列表渲染为 Python repr（"[[0, 0], [153, 153]]"）
- **原版缺陷**：中文 Windows 上 configparser 用 GBK 读 UTF-8 config.ini → 导出即崩，需 PYTHONUTF8=1；我们不用 configparser，无此问题
- **教训**：①一次 edit 相邻行新增+替换会重复行（上次的教训再次防范：改完 grep 计数）；②bash heredoc 内含 CJK+反斜杠时 JSON 转义易错，改用 write 工具；③image 包许可 MIT ≠ 01 表误记 Apache-2.0——S6 核查要趁早
- **回填**：01 §5 S5 勾选；06 §2 S5 行；ADR-003 决策回填+状态行；03 §1.2/§3.1 注记/§3.3 新规则行；spike/README.md S5 章节

## [M0 Spike] S7 安全面 — 通过（33/33）
- **动作**：对照实验（原版 Jinja2 非沙箱会执行 `''.__class__.__mro__[1].__subclasses__()` 列出全部类）→ 给 S5 求值器补运行时限制（长度 ≤1024、深度 ≤32、整数溢出容错）→ S5 回归 21/21 无损 → 写 `s7_validator.dart`（导入校验草稿，W1 搬运）+ `s7_security.dart`（33 用例）→ 16 向量落盘 fixtures/security/
- **结果**：表达式攻击 12（10 拒绝 + 2 降级空输出）；值注入 2（**单遍求值**：EXIF 值中 {{}} 不重解析）；恶意模板 16 全拒（4 种路径变体、51 节点、2001 字符、>1MB、非 UTF-8、select 三态）；误杀对照 2（原版模板 + x 扩展键通过）；静态 no-eval 1
- **定稿要求（已写入 02 §9 / 03 §3.3）**：求值器纯函数——auto_logo 的 Logo 清单由 Env 注入（spike 用 Directory 模拟）；单遍求值语义入 03；W2 字体 magic bytes 规则已列
- **回填**：01 §5 S7、06 §2 S7、02 §9（2 行更新）、03 §3.3（2 行）、spike/README S7 章节、根 README、ADR-003 实际结果补 S7 佐证
- **教训**：grep 目标文本时注意反引号/括号差异（两次 edit 未命中后先 grep 原文再改）

## [M0 Spike] S4 EXIF 覆盖 — 通过（72/72，A3 成立）
- **样片**：7 品牌 Commons 原图（Canon R6/Nikon Z6/Sony A7M3/富士 X-T4/DJI FC6310/iPhone 15/三星 S23U）；manifest 含许可署名。用户指示停止找图后已停止
- **真值**：exiftool.org 下载真 exiftool 13.67 独立 exe（tools/exiftool/），按原版同款 `-d '%Y-%m-%d %H:%M:%S%3f%z' -j` 调用生成 GT（exiftool_gt.json）
- **结果**：package:exif 读取率 72/72 + PrintConv 格式化一致率 72/72；A3 成立不触发自研解析器
- **W2 定稿 7 项（核心价值）**：①键名差异 4 处（Focal35 Format/Film、ExifImageHeight/Length、CreateDate/DateTimeDigitized、ShutterSpeed/Value）②三星尺寸在 0x0100（IFD0/ExifIFD），0xA002 仅缩略图 IFD（Thumbnail 前缀隔离）③iPhone/富士/DJI 无 EXIF 尺寸→SOF 兜底（exiftool [File] 组语义，已实现 readJpegSofSize）④printable 格式不统一（ExposureTime 已转换 vs FNumber 原始分数）⑤Composite 陷阱（首张 canon DoD 图日期为 IPTC 派生，换片解决）⑥时区：exiftool -d %z 用运行机本地时区（不应用 OffsetTime）→ W2 同策略 ⑦exif 包 2023-10 后无发布（维护停滞，封装隔离决策强化）
- **格式化器（S4 实现并验证）**：FNumber %.1f、APEX 光圈 2^(v/2)、APEX 快门 2^(-v)→"1/N"（2^x 需整数/分数分离实现——纯 e^(x·ln2) 泰勒级数在大指数下精度崩，1/6711→1/5958 的教训）、Focal35 "N mm"、日期冒号→横线
- **网络坑（记录）**：①urllib 走 Windows 注册表代理→403，改 curl 子进程 ②Wikimedia 拦长 UA（含 example.com 联系方式）→ 短 UA 可用 ③upload.wikimedia 原图 429 是瞬时限流：短重试风暴会加剧，长间隔（90s+）+品牌间隔 30s 稳定 ④缩略图剥 EXIF 不可用 ⑤dpreview/flickr/openverse 全被代理 IP 拦 ⑥GitHub raw 可用
- **回填**：01 §3.4 A3→事实、§5 S4；03 §3.4 ImageWidth 行（SOF 兜底）；06 §2 S4；ADR-004 决策回填（S4 部分）+状态行；spike/README S4 章节+S6 表加 exif 行；.gitignore（exif_samples jpg、tools）；根 README

## [M0 Spike] S3 HEIC 解码 — 部分通过（Android ✓ + Win 意外 ✓）
- **设备**：OPPO PKT110（Android 17 / API 37），integration_test 4/4 HEIC 解码通过（iPhone×2 + Android heif + 合成 + PNG 对照）
- **Windows host 意外**：flutter_tester 在 Win11 26H2（系统 HEVC）可解 HEIC → A2 修正：「尽力解码、失败降级」而非「必然不支持」；已同步 00/02/05/ADR-004（注意：像素可解 ≠ EXIF 可读，HEIC EXIF 仍 P1）
- **未测**：iOS/macOS（M3）、Android API 26（无设备）、Linux（无环境）；Windows 桌面 app 待 S1 复核
- **判定**：heic_channel 维持按需兜底（不必选）；A2 Android 部分成立
- **环境坑（W0 资产）**：①JDK 25 → Gradle 9.5 守护进程 native OOM 崩溃，Android 构建锁 JDK 21（D:\tools\jdk-21.0.13.1+2，gradle.properties org.gradle.java.home）②本机 commit 内存常态紧张（60/61GB），Gradle 调 1.5G 堆+2 worker（用户关应用后 12.6G 可用）③NO_PROXY 未设 → flutter test WebSocket 被本地代理拦 ④SDK 装齐（platform-36/build-tools 36）⑤首次构建 600s（含 NDK r28c 下载）
- **教训**：①用户说「卡住」时先查真相——测试其实已通过，是回复没发出 ②pubspec 多处 edit 一批失败后要逐项重验（integration_test 漏加导致白跑一次构建）③Windows 进程 spawn 的 PATH 与 bash 会话不同（Gradle 找不到 java）→ 项目级 gradle.properties 比 export 可靠
- **回填**：01 §3.4 A2 + §5 S3；06 §2 S3；ADR-004（决策回填补 S3、接受的代价修正、状态行）；05 §1 矩阵 + §4.1；00 §3.4；02 §11 DecodeError；spike/README S3 章节 + 状态总览；.gitignore；根 README

## [W0] 工程初始化 — 完成（commit 558a075）
- **动作**：LICENSE(Apache-2.0)+NOTICE；`flutter create --project-name lensmark --org io.github.lensmark --platforms=五端 .`（根目录，README/.gitignore 保留）；analysis_options 严格模式（strict 三件套+扩展 lints，spike/** 排除）；main.dart 最小占位；lib/ 分层骨架 24 目录（各带 README 职责）；assets（7 模板+18 Logo）+fixtures（模板/S7 向量/S4 真值）；CI 骨架（analyze+test+三桌面+Android，subosito/flutter-action 3.50.2）；git init 首提交 360 文件
- **验证**：`flutter analyze` 零警告 ✓；`flutter test` 1/1 ✓；`flutter build apk --debug` 119s 成功 ✓（CI 待推 GitHub 验证）
- **坑**：①flutter 工具会自动往 analysis_options 追加 analyzer 段（duplicate key parse error）——改完必须重跑 analyze ②**Flutter 3.47+ `flutter/material.dart` 已弃用 → `material_ui` 包**（模板 pubspec 自带依赖，import 要改）③主工程 gradle.properties 也要锁 JDK21+小内存 ④deprecated lint（unnecessary_await_in_return）直接删 ⑤依赖排序（sort_pub_dependencies）会咬模板的默认顺序
- **遗留**：applicationId `io.github.lensmark` 无 owner 段（发布前定，README 启动信息表待更新）；iOS/macOS/Linux 构建未本机验证（CI 验）；S1 悬挂；`<owner>` 待用户 GitHub 用户名

## [W1] 表达式与编解码 — 完成（128/128 全绿）
- **动作**：core/errors.dart（TemplateError 带 node/slot/offset）；model.dart（薄模型动态 Map）；expressions/ 六文件（value/lexer/parser/env/evaluator/methods/filters，auto_logo 改 **Env 注入 LogoAsset 清单**，零 I/O）；expressions.dart 公共 API（evaluate/renderTemplate，长度 1024/深度 32/语句块拒绝）；json_codec.dart；validator.dart；assets/schema/template.schema.json
- **测试**：expressions_test（44 yaml 用例+5 renderTemplate 语义）、round_trip_test（7 模板×3 context 渲染逐字节=原版真值 21 组 + Codec 语义等价 + Validator 无误杀 + F6 渲染合法 21 组）、validator_test（16 安全向量+7 边界）、codec_test（4 结构错误+4 语义）→ 128/128；analyze 零警告
- **fixtures**：expressions.yaml（44 用例手写规格化——S5/S7 语义）、expected_render/（21 真值）、security/（16 向量）；新依赖 yaml 3.1.4（dev-only，BSD-3，2026-08 发布，01 §4 已更新）
- **实测修正（已回填 03）**：①原版尼康/背景模糊模板 weights=[100,-100]、offset=[0,-vh(3)] 用负数 → 「非负列表」规则过严误杀，改为 select 非负整数/其余数字（可负）②含 {{ 的二次解析字段（offsets="{{[[0,0],[vh(5)]]}}"）求值前非 JSON → 导入校验跳过
- **教训**：①**test/group 注册发生在收集阶段——夹具必须同步读取，setUpAll 延迟填充会导致循环注册 0 个测试且静默通过**（连续踩 2 次！「用例数量覆盖」测试会掩盖）②YAML 双引号里 `\\` 是转义——表达式含反斜杠要写 `\\\\` ③把「重写」当「修补」用——缩进乱时直接重写文件更快
- **回填**：06 §3 W1 ✅；03 §1.2 + 导入校验表（负数/{{ 跳过）；01 §4（yaml）

## [W2] EXIF 与资产 — 完成（JPEG/PNG 侧，157 全绿）
- **动作**：core/exif/ 五文件（image_size[SOF+PNG IHDR]、exif_tool_keys[S4 映射表+别名键]、exif_normalizer[PrintConv 格式化+2^x 整数/分数分离]、focal_35mm[计算公式]、exif_reader[编排]）；core/fonts/（font_repository + font_alias[普惠体→NotoSansSC]）；core/logos/brand_logo_resolver（Make 匹配→LogoAsset→ExpressionEnv 衔接）；platform/exif_channel.dart（HEIC 契约，实现 W6）；errors.dart 补 ExifError
- **测试**：157/157 全绿（analyze 零告警）——exif_reader_test 7 样片 **101/101 字段一致**（宽于 S4 的 72：加入 LensMake/FocalLength/ApertureValue/ModifyDate）；image_size（合成字节+7 样片）；focal_35mm 公式（APS-C ×1.5 系数）；font_alias 6 例；brand_logo 5 例
- **设计决策**：①归一化输出 ExifImageWidth/Height 别名键（对齐原版 exif dict 键面），值固定主图尺寸（exiftool -j 跨 IFD 重复时报缩略图值 512 的怪癖不跟随——语义更正确）②FocalLengthIn35mm 计算兑底真实样片无验证样本（都有 0xA405），公式合成单测+标注 ③字体资产（Roboto 已可从 upstream 拷入测试，Inter/NotoSansSC 正式引入留 W3 渲染联调）④exif 依赖 license 核实 MIT（bigflood/dartexif，2025-05 有 push）
- **教训**：①测试断言自定义类型必须实现 ==/hashCode（ImageSize 打印相同却 fail）②造测试数据先手算期望值（APS-C XRes 写大 10 倍）③夹具目录混非目标文件要过滤后缀
- **回填**：06 §3 W2 ✅（JPEG/PNG 侧）；errors.dart（ExifError）

## [W3-B1] 流水线骨架 + 11 非文本处理器 — 完成（187 全绿）
- **动作**：pipeline/（processor 基类+注册表、render_context[scale 感知+ImageBytesResolver 注入]、param_util[宽容转换+Pillow ImageColor 语义]、pipeline_executor[02 §4.1 语义复刻]、canvas 工具）+ processors/（generators[solid/gradient easing 多 stops 采样/image 预览缩放]、geometry[resize 绝对×scale/比率不乘、crop 居中+相对偏移（原版 filters.py 确认）、margin、margin_with_ratio 缺省取 EXIF 比]、shape[rounded/shadow 2×radius/blur MaskFilter/trim 像素 bbox]）
- **测试**：executor 语义 6/6（继承/select flatten/merger 收集/越界/未知）+ 处理器行为 25/25 + Golden 5 基线（机制建立）→ 全量 187/187、analyze 零告警
- **语义确认（对照原版源码）**：crop offset = 相对居中偏移（filters.py:557-563）；margin_with_ratio 缺省 = EXIF 宽高比；Pillow GaussianBlur radius ≈ σ（MaskFilter 直用，Golden 校准待 B2 全量对照）
- **教训**：①**sub-processor 文件在子目录，相对 import 要多一层**（生成器文件还写错了 path 落到 ./D/——同一次手滑两处）②Dart 类型提升不追踪复合布尔（hasW = w!=null&&w!=0 后 w 仍 int?）——提前判空提取 ③测试断言自定义类型要 ==/hashCode ④子类字段覆盖父 getter 与 @override 注解 lint 互斥——用 getter + 行级 ignore ⑤write 工具偶发把 D:/ 绝对路径解析为相对（检查产物位置！）
- **B2 待办**：rich_text/multi_rich_text（ParagraphBuilder+粗体×1.13+trim 裁切+缩放到 height）、watermark 族（9 宫格布局常量对照 filters.py）、alignment/concat；Inter/NotoSansSC 字体引入；7 模板×3 样片全渲染 Golden + SSIM 对照原版

## [W3-B2] 文本/水印/合并器 — 完成（213 全绿，端到端 7/7）
- **动作**：text.dart（512pt 排版→trim 上下→缩放 height×1.13 粗体；multi=段生成+concat 递归）；watermark.dart（原版 filters.py 逐行复刻：12% 条/30% 槽/5% 中距/0.3% 分隔线/2% common/右对齐 min 特例/offsets 取负）；mergers.dart（alignment weights 升序重排+offsets 负向、concat 方向/spacing）；alignment.dart（别名归一 start/center/end）；RenderContext 加 processorLookup（子流水线递归，typedef 避免循环 import）
- **测试**：text 6（高度/粗体/trim/scale/multi）+ mergers 7（对齐/偏移/重排/方向/spacing）+ watermark 5（条高截断/四槽递归/右logo+分隔线/timestamp/17 注册完整）+ **端到端 7/7：7 模板渲染尺寸=原版输出**（1232×896/1620×1080/1800×1460 等）→ 全量 213/213
- **语义对齐修正**：①原版 int()=截断（默认值计算 round→truncate，差 1px）②is_bold 才触发 ×1.13（font_path 指粗体文件≠is_bold）③weights 升序=权重小先画在下层 ④小图 delimiter_width 截断为 0（不可见——原版同款）⑤text_alignment 缺省走 concat 默认
- **教训**：①`D:/` 路径在 write 工具里偶发解析为相对（第三次踩！rm -rf D 时把 text.dart 一起误删——**先 mv 再 rm**）②watermark 右 logo 缩放必须在绘制回调外预缩放（回调是同步的）③测试直构 RenderContext 时记得传 processorLookup（槽位递归会静默走空白兜底——nonWhite=0 才发现）
- **待办（W3 收尾）**：Noto Sans SC 字体引入（OFL 下载）；7 模板像素级 SSIM 对照（scripts/compare_with_original.py）；文本度量与 Pillow 差异的视觉校准（Golden 像素对比）
