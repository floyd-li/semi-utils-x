# LensMark

> 跨平台照片水印工具：读取照片 EXIF（机身/镜头/曝光参数/时间），按模板合成带相机品牌 Logo 的水印条，批量导出。Windows / macOS / Linux / Android / iOS 单代码库。

**LensMark** 是 [leslievan/semi-utils](https://github.com/leslievan/semi-utils)（Apache-2.0）的跨平台重构：保留原版模板 JSON 双向兼容，以原生 UI（Flutter）重新交付——离线、本地处理、无网络上传。

## 功能（当前开发状态）

- ✅ 原版 7 模板开箱即用（标准水印 / 背景模糊 / 尼康专用 / 右下角参数 / 文件夹名+参数 / logo居中 …）
- ✅ 模板 JSON 双向兼容：原版模板导入即用；导出的 JSON 原版可执行
- ✅ 表达式子集求值器（Jinja2 语义对齐，沙箱白名单，无 eval）
- ✅ EXIF 读取（纯 Dart，7 品牌样片验证 100% 字段覆盖 + exiftool PrintConv 格式语义）
- ✅ 17 个处理器（含九宫格水印条、高斯模糊、圆角阴影、渐变画布…），预览与导出同一渲染器
- ✅ 桌面三栏 UI（照片库 / 实时预览 / 检查器）/ 移动三步流（选片 → 编辑 → 导出）
- ✅ 批量导出（JPEG q90 + 4:2:0 / PNG；进度 / 取消 / 失败继续）
- 🚧 用户模板管理（JSON 高级编辑已就绪；可视化编辑器开发中）
- 🚧 HEIC 输入（Android/iOS/macOS）；Windows 视系统 HEVC 尽力解码
- 🚧 i18n（zh/en）、应用商店打包

## 快速开始

### 开发环境

```bash
# Flutter 3.50.2（FVM 锁定，见 .fvmrc）
fvm flutter pub get
fvm flutter analyze      # 严格模式，零告警为出口标准
fvm flutter test         # 239+ 测试
fvm flutter run -d windows   # macOS / linux / android / ios 同理
```

### 使用（桌面）

1. 「添加照片」选择图片（或直接拖入照片库）
2. 顶栏选择内置模板（或检查器「高级：编辑 JSON」）
3. 「导出」→ 进度 → 结果（默认输出到临时目录/LensMark，可在输出 Tab 更改）

## 文档

| 文档 | 内容 |
| --- | --- |
| `docs/research/semi-utils-analysis.md` | 原项目调研（17 处理器、模板 schema、流水线语义） |
| `docs/design/` | 设计方案 v1.1（00–06 + ADR-001~004） |
| `spike/README.md` | M0 Spike 验证证据（性能/兼容/安全/EXIF） |
| `fixtures/` | 测试资产（表达式用例 / 安全向量 / SSIM 报告） |

## 许可

- 本项目：**Apache-2.0**（见 `LICENSE`；源自 semi-utils，见 `NOTICE`）
- 内置字体：Roboto（Apache-2.0）、Noto Sans SC（OFL 1.1）
- 品牌 Logo 为各厂商商标，仅作为用户照片水印用途随应用分发（README 声明归属）
