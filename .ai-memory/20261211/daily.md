
# Daily · 2026-12-11

## [W3 收尾] SSIM 像素对照 — 7/7 PASS（W3 出口达标）
- **SSIM 对照链路**：e2e 测试加 LENSMARK_DUMP=1 模式（dump rawRgba 7 模板）→ spike/python/ssim_compare.py（16×16 分块 SSIM + 全图，非文字块=SSIM≥0.9 比例）→ fixtures/ssim_report.json
- **初次结果**：5/7 PASS；尼康/背景模糊 DIFF（69/70%）→ 根因排查三连：①σ 扫描 MSE 不随 σ 变 → ②字节对比 86% 相同 → ③方差对比 ours 268 vs Pillow 60（**根本没模糊**）→ **根因：MaskFilter.blur 只模糊 alpha 蒙版，对不透明图像无效**
- **修正**：BlurProcessor 改 `Paint()..imageFilter = ImageFilter.blur(σ, tileMode: clamp)`（作用于像素内容；clamp 对齐 Pillow 边缘扩展）→ σ 扫描重跑：**σ=radius×1.0 最优**（方差 64≈60、MSE 73.7）→ SSIM 7/7 PASS（尼康/背景模糊 69→92%、70→93%）
- **Noto Sans SC 引入**：assets/fonts/NotoSansSC-{Regular,Bold}.otf（noto-cjk SubsetOTF，OFL 1.1，8MB×2）+ OFL.txt + FontRepository 注册
- **W3 总结**：213+ 测试全绿、17 处理器、端到端尺寸 7/7 = 原版、SSIM 7/7 ≥ 0.9、analyze 零告警
- **教训**：**MaskFilter（alpha 蒙版）vs ImageFilter（像素内容）**——整图模糊/滤镜必须用 ImageFilter；MaskFilter 适合阴影蒙版。诊断链（σ 不敏感→字节对比→方差对比）值得复用

## [W3 收尾补充]
- Golden blur 基线随 ImageFilter 修正重新生成 ✓；全量 214/214 + analyze 零告警
- fixtures/ssim_report.json 入库（回归证据）

## [W4] 编码与批量任务 — 完成（227 全绿）
- **动作**：core/encode/（jpeg_encoder[Isolate.run 纯值闭包]、png_encoder[toByteData 原生]、encode_settings）；core/jobs/（batch_job + job_models；RenderEngine 拆接口注入）；core/storage/output_sink（命名 {stem}_wm + 冲突三策略）；core/render/render_engine（解码 targetEdge→求值→流水线编排，接口化）
- **测试**：编码 7（JPEG magic/SOF 0x22 4:2:0 硬验证/质量体积/PNG/冲突×4）+ 任务 5（进度 6 条/失败继续/取消 ≤1 张/PNG 分支/idle 取消安全）→ 全量 227
- **分段基准（12MP 口径, i5-12400）**：解码 133ms + 渲染 46ms + 编码 948ms = **1127ms（预算 3000ms 的 38%）**——S2 的编码 523ms 预估在 Isolate+4:2:0 下实测 948ms（含 wrap/quant 表），仍宽裕
- **坑**：①Isolate.run 闭包捕获 ui.Image → unsendable（提取 width/height 纯值）②BatchJob 需要 RenderEngine 接口注入 → 把具体类拆成 interface + DefaultRenderEngine（顺带对齐 02 §2「对外暴露接口」）③fonts 从 PhotoInput 提升为 BatchJob 级（批级资产）
- **回填**：06 §3 W4 ✅

## [W5-B1] 设计系统 + 应用壳 — 完成（231 全绿）
- **动作**：design_system/（tokens[色彩/形状/间距/字号] + theme[暗亮 ThemeData] + widgets[AppButton/SegmentedControl/EmptyState/QfProgressBar]）；app/（state[Riverpod: 主题/照片队列/当前照片/模板选择]、desktop_shell[三栏 300/自适应/340 + 工具栏 + 状态栏]、photo_library_pane[file_selector 添加 + 96px 网格 + 选中边框]、preview_pane[InteractiveViewer + 底栏尺寸]、inspector_pane[模板|输出 Tab 头]、template_library_widget[内置 7 模板列表]）；main.dart 接 Riverpod+主题
- **新依赖**：flutter_riverpod / go_router（路由 B2 用）/ file_selector（官方）
- **测试**：shell_test 4（override 注入模板数据）+ widget_test 重写 → 231/231
- **大坑（重要）**：**flutter_test 中跨测试的 rootBundle asset 加载顺序污染**——第一个测试后，后续测试的 rootBundle.loadString 永不完成（fake async 下平台通道真异步被吞）。解法：模板加载改 **FutureProvider + 测试 overrideWith 注入**（Riverpod 正统），不再依赖 initState 异步。另：①TabBarView 动画导致 pumpAndSettle 超时 → 自定义 Tab 头 ②material_ui 的 MaterialApp/ThemeData 是独立类型，须全套 import material_ui（main/theme/测试一致）③flutter_test 的 view.physicalSize 需 Size（dart:ui）+ reset ④console GBK：测试输出重定向到文件后 python 双编码解码读取
- **回填**：无（新 UI 代码）

## [W5-B2] 导出流与真渲染预览 — 完成（231 全绿）
- **动作**：export_state（设置/运行 Notifier）、export_controller（runExport 编排 BatchJob + SharedRender 单例惰性字体装载）、output_settings_tab（格式/质量/边长/冲突/目录 + file_selector 目录选择）、export_dialog（进度/结果/取消）、toolbar 导出按钮、status_bar 进度条、preview_controller（120ms 防抖 → RenderEngine → AsyncValue 三态）+ preview_pane 真渲染（RawImage + ErrorCard）
- **测试**：231/231（shell_test override 注入根治 asset 顺序污染）
- **大坑**：①**flutter_test 跨测试 rootBundle 顺序污染**（首个测试后 asset 加载永不完成）→ FutureProvider + overrideWith 注入根治 ②MaskFilter vs ImageFilter（W3 已修，B2 复发排查 30 分钟——Golden 基线要随实现更新）③Isolate.run 闭包捕获 ui.Image → unsendable（提取纯值）④extension 成员不能叫 extension（关键字）⑤material_ui 独立 ThemeData 类型——全套 import 统一 ⑥pumpAndSettle 遇持续动画（InkSparkle）超时 → 移除 splashFactory 或固定 pump
- **架构决策**：RenderEngine 拆 interface（02 §2 对外接口约定）；SharedRender 单例惰性初始化（字体装载不阻塞启动）；fonts 提升为 BatchJob 级

## [W6 部分] 移动三步流 + 断点分发
- **动作**：breakpoints.dart（800/1200 断点函数）；main LayoutBuilder 分发（<800 MobileFlow / ≥800 DesktopShell）；mobile_flow.dart 三步流（NavigationBar 底导 + AssetPicker 多选 → PhotoItem 队列 + 编辑全屏预览 + 模板列表 + 导出对话框复用）
- **新依赖**：wechat_assets_picker 10.1.3 / gal 3.0.1 / share_plus 13.3.1（S6 许可待查——W6 完成时）
- **测试**：mobile_flow_test 5（断点函数/组件空态/编辑提示/1280 桌面分发/390 移动分发）→ 全量 236/236
- **关键架构决策**：**移动子树自带 material 系 MaterialApp**——wechat_assets_picker 深依赖 flutter/material（Localizations 类型不同源），与 material_ui 外壳无法共享 Localizations；隔离边界=两棵 MaterialApp 子树。桌面（material_ui）与移动（material）各自完整
- **坑**：①tester.view.physicalSize 是物理像素（390×dpr3 才是 390 逻辑宽）②NavigationBar 窄屏压缩 label 不可 text-find ③mobile_flow 文件一度被清空（write 工具异常中断后 rm D 残留——重写完整版）
- **W6 剩余**：gal 保存相册 + share_plus 分享接线（导出结果页）；生命周期持久化（切前台恢复）；Android 真机集成测试（S3 环境）

## [W8 部分] 发布准备 — Android release 构建 ✓
- **动作**：README 面向用户重写（功能矩阵/快速开始/文档导航）；Android label=LensMark；`flutter build apk --release` 成功（app-release.apk）
- **大坑**：**Kotlin 增量编译缓存「Could not close incremental caches」**（4 插件 file_selector/share_plus/video_player/photo_manager 全挂）→ **`kotlin.incremental=false` 解决**（本机 D 盘目录句柄/杀软干扰增量缓存关闭；与代码无关）
- **Flutter 3.50 新事实**：`android.builtInKotlin` 模板默认 false；设 true 后错误不变——根因就是增量缓存，与 Kotlin 来源无关
- **出口**：239/239 全绿 + analyze No issues found + release APK 产出
- **W8 剩余**：五端打包脚本/CI 发布流水线、商店清单、i18n（zh 需 flutter_localizations）、应用图标

## [真机验证] 发现并修复 material_ui × 生态插件类型边界（重要架构修正）
- **过程**：release 装机 → 启动 → 截屏灰屏(181) → uiautomator 确认前台是我们的包但无文本 → debug 装机红屏(136,0,0)=错误屏 → flutter run 附加抓到完整异常：**AssetPicker "No MaterialLocalizations found"**
- **根因**：material_ui 的 MaterialApp 提供 material_ui.MaterialLocalizations 类型，而 wechat_assets_picker 检查 flutter/material.MaterialLocalizations——**两个库的同名类不是同一类型**。桌面壳用 material_ui，picker 在 flutter/material 子树 → 类型不匹配
- **决策（架构级）**：**全项目回归 flutter/material**（13 文件迁移），加 flutter_localizations（GlobalMaterialLocalizations zh+en）；material_ui 的 deprecation info 行级 ignore。理由：生态插件（wechat_assets_picker/gal/share_plus/file_selector）全是 flutter/material 系，material_ui 生态未成熟（C6 生态成熟约束）；deprecation 是 info 不阻塞
- **同时确认**：**Flutter 3.50 已弃用 Impeller opt-out**（libflutter.so 内嵌 "[Action Required]: Impeller opt-out deprecated"——EnableImpeller=false 被忽略）。MTK 平板 Impeller Vulkan 首帧渲染问题待 flutter 修复/设备驱动更新；Skia 回退 flag 也不可用（3.50 移除）
- **测试**：239/239 全绿 + analyze 零告警（No issues found）
- **装机中断**：设备 USB 断连（待重连复验 AssetPicker 权限流程）
- **教训**：①「同名类不同库」是 Dart 生态迁移期最大陷阱（material 拆分期）②真机验证必须早做——类型边界问题单测/桌面全绿也测不出 ③wechat_assets_picker 的权限错误（PermissionState.denied）需要 manifest READ_MEDIA_IMAGES（Android 13+）+ 系统授权对话框

## [真机验证 W6] 两个真机 bug 修复
- **bug1（模板选择无效果）**：MobileFlow._EditStep 只显示原图（Image.memory）没接渲染引擎 → 接 previewRenderProvider（真渲染 + 错误卡 + 渲染中指示）；顺带修 preview_controller 缺 provider 声明 + 同目录 import 误写 ../
- **bug2（导出转圈）**：EncodeSettings.maxEdge 默认 null → 相册原图 12-48MP 全分辨率跑流水线，Picture.toImage 在 MTK+Impeller 大图挂死 → 默认 4096 + renderToImage 30s 超时保护（TimeoutException）+ export 分段耗时日志（debugPrint export|stage|+ms）
- **待用户操作**：权限对话框授权 → 选照片 → 编辑页看渲染 → 换模板 → 导出计时
