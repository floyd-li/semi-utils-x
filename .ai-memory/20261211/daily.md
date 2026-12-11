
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
