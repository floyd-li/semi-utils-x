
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

## [真机验证 W6] 第三轮修复：HEIC 挂死防护（cb5e872）
- **现象**：真机相册 HEIC 照片（OPPO 默认存储格式）进渲染链路挂死
- **根因**：HEIC 字节（ISO BMFF 容器）进 package:exif 的 JPEG 解析器会挂死（不是抛异常，是永不返回）
- **修复**：① detectContainer 魔数检测（JPEG/PNG/HEIF brand heic/heix/hevc/mif1/msf1，大小写不敏感）② render engine HEIC 分流 → 空 EXIF（模板变量走 default；ExifChannel 平台通道契约已备，实现属后续）③ EXIF 解析 15s / 解码 30s 超时兑底 ④ 预览 maxEdge=2048 解码级限边（导出仍为设置值）
- **教训**：**第三方解析器对不支持容器可能挂死而非报错**——入口处必须先验容器魔数；超时保护是挂在纯 Dart 同步解析循环上的唯一保险
- **测试**：detectContainer 单测 +6（244/244 全绿）；HEIC 解码分支 flutter_tester 无法确定性覆盖（真机已验证）
- **注意**：HEIC 照片当前预览/导出可用（解码走 Impeller/Skia 原生硬解）但 EXIF 变量（Make/Model/焦距）走 default——ExifChannel 平台通道实现后才能显示真实 EXIF

## [真机调试 W6] 「渲染中」永转与导出冻结 —— 两个状态机 bug（fd7b85e）
- **现象**：编辑页永远转圈「渲染中…」；导出对话框打开后永远转圈。曾误判为 HEIC 解码挂死/超时失效
- **定位手段**：flutter run --debug 附加（FIFO 管道持 stdin 支持热重载 R/r）→ Dart VM Service getVM/getStack → 分段日志热重载注入 → 真实根因浮出
- **bug A（编辑页永转）**：TemplateSelection 初始 null → renderNow 空态返回（PreviewState() 恰好满足 loading==true）→ UI 把「未选模板」当渲染中。修复：_EditStep initState 默认选中第一个内置模板 + 预览区区分 template==null（引导选模板）与渲染中
- **bug B（导出冻结）**：_ExportDialog.initState 同步 runExport → reset() 改 provider → Riverpod「widget tree building 期间修改 provider」未捕获异常（365 帧栈）。修复：postFrameCallback 延后一帧启动（桌面共用组件同享）
- **教训**：①AsyncValue 三态设计里「空态」和「loading」容易混为一个 UI——语义上必须拆开 ②initState 里禁同步改 provider（Riverpod 铁律），postFrameCallback 是标准出口 ③「转圈」不等于「在工作」——先验证下游函数是否真的被调用（分段日志）再怀疑挂死 ④uiautomator 对 Flutter 视图 dump 不可靠，tap 坐标要靠截图映射 ×dpr
- **环境坑**：①flutter_tester WebSocket 被代理劫持——不只 NO_PROXY，要 unset http_proxy/https_proxy 全家 ②Windows 下 flutter run 无 SIGUSR1——热重载用 mkfifo+tail -f 管道持 stdin 发 r/R ③HTTP 直调 reloadSources 缺 kernel 编译服务不可行（必须走 flutter_tools）
- **真机实测（OPPO PKT110，JPEG 照片 5.8MB 8168×4402）**：字体装载 4 个 OK；解码 4-99ms；预览渲染端到端 99-161ms；换模板即时重渲 99ms；导出 1 张 996ms（渲染 156ms+编码 683ms）→ 产物 IMG_..._wm.jpg 4096×2201 SOF0（maxEdge=4096 + {stem}_wm 命名验证）；244/244 全绿
- **picker 附带发现**：①Glide 对部分资源 setDataSource failed 0xFFFFFFEA（HEIC 缩略图请求失败，异步不阻塞流程，待跟进）②「从相册选择」按钮 photos 非空后禁用——想追加照片无入口（产品问题，待议）
- **待验证**：HEIC 照片端到端（detectContainer 已单测，真机选 HEIC 照实测未做）；生命周期持久化；集成测试

## [W6 导出闭环] gal 保存相册 + share_plus 分享（2d3c16f）
- **痛点**：导出产物写在应用私有 cache（Directory.systemTemp）→ 相册不可见
- **实现**：runExport 完成后逐张 Gal.putImage(path, album: 'LensMark')（不存在自动建相册，MediaStore 入库 → Pictures/LensMark/）；单张失败不阻断；ExportRunState.gallerySaved 计数 → 结果页「已保存到相册 n 张」+ 分享按钮（SharePlus 多文件）
- **权限**：Android 10+ 免权限（MediaStore）；9- 补 WRITE maxSdk=28；iOS NSPhotoLibraryAddUsageDescription
- **真机验证**：导出后 content query 见 IMG_..._wm.jpg @ Pictures/LensMark/（4096×2201）为最新 Row 0；分享面板拉起正常（微信/小红书/互传全量目标）
- **W6 剩余**：ExifChannel 平台通道实现（HEIC EXIF，Kotlin androidx.exifinterface + Swift ImageIO）；集成测试

## [W6 后续三连] picker 追加 + HEIC 端到端 + 生命周期持久化（cf9a160）
- **picker 追加入口**：「从相册选择」不再因队列非空禁用（文案变「继续添加照片」）
- **HEIC 端到端真机验证 ✅**：Camera 相册选 IMG20261207231515.heic（1.4MB）→ decode 硬解 242ms → detectContainer 正确分流（空 EXIF，模板变量走 default 占位）→ 渲染 291ms → 导出 2225ms（4096×6116 = 4096 宽解码 + 水印带）→ gallery saved → MediaStore 确认 IMG..._wm.jpg 入库
- **生命周期持久化**：AppPersistence（shared_preferences）只存 asset id 字节不入库，恢复时 AssetEntity.fromId 重读 originBytes；队列/当前照片/模板/主题变化即持久化（notifier 内挂点）；启动 postFrame 异步恢复不阻塞首帧
- **真机验证**：选片→编辑→force-stop→重启：队列/模板/渲染全部自动恢复；照片被删场景 load 时跳过+清空记录
- **坑**：photo_manager 3.x AssetEntity.id 已是 String（不是 int）；flutter run 附加方式反复 Lost connection——真机调试改用 build+install+logcat 更稳；PowerShell taskkill 传 PID 的 //T //F 在 bash 转义下失效，用 Stop-Process -Name

## [W6 选片增强] 自由增删 + picker 勾选提示（9f986ed）
- **需求**：①选片页支持删除已添加照片 ②picker 打开时已添加照片显示勾选（防重复）
- **实现**：网格每张右上角 X 按钮（删 currentPhoto 时顺延剩余第一张）；pickAssets 前
  队列 assetId → AssetEntity.fromId 预载为 selectedAssets（picker 原生绿勾+计数）；
  Confirm 按 assetId 过滤已存在项——勾选仅提示，取消勾选不删队列（删除走按钮防误删）
- **真机验证**：勾选 1/2 ✓ → 空 Confirm 不重复 ✓ → 删猫后队列剩 1 ✓ → picker 勾选同步消失 ✓

## [W6 导出增强] 质量 0-100 + 真实进度条（7ddfe72）
- **移动导出步骤**：质量滑条 0-100 + JPEG/PNG 切换 + 按钮带张数（空队列禁用）；**选片完成即默认选中模板**（ensureTemplateSelected 抽公共函数，_pick 与 _EditStep 共用——修「选片→导出直通」时「请先选择模板」Snackbar 挡路）
- **桌面输出 Tab**：质量滑条 min 40→0；**修 4:2:0 开关错调 setQuality 的 bug**（补 setChroma420——此前开关从未生效）
- **导出对话框进度**：progress 未到时不确定 LinearProgressIndicator+「准备中…」（原转圈）；有进度显示条+阶段（渲染/编码/写出）+百分比
- **真机验证**：同源质量 60→944KB、84→1658KB 单调递增（90→1904KB）；冲突 rename「_wm_1_wm.jpg」；进度条 100%+阶段文案
- **教训**：①真机自动化验证要防「结果页对话框挡住后续 tap」——每步操作前截图核对 UI 状态，否则误判功能失效（本次质量 95 第一次验证因对话框挡路根本没执行）②产物再入相册可被再次选入队列（_wm_wm 命名链语义正常，暂不防护）

## [W6 图片预览] 选片/编辑点击全屏查看
- **photo_viewer.dart**：通用查看器（PageView 滑动 + 捏合缩放 + 双击 1x↔2.5x 以双击点为中心 + 关闭/文件名/页码）
- **接入**：选片缩略图 onTap → 全屏（initialIndex 定位）；编辑渲染预览区 onTap → 全屏渲染结果（InteractiveViewer 外包 GestureDetector，tap 与缩放手势不冲突）
- **真机验证**：选片全屏 ✓ 双击放大 ✓ 编辑渲染结果全屏（含水印条）✓
- **坑**：Flutter 3.50 Matrix4 translate/scale 弃用 → translateByDouble/scaleByDouble；late final 初始化器不能访问 widget（initState 赋值）
