// 字体别名表（03 §5：不随包分发阿里巴巴普惠体，模板字体名映射到内置字体）。
// 解析顺序：完全匹配内置 family → 别名表 → 文件名 stem 匹配 → 回退。

import 'font_repository.dart';

const Map<String, String> _alias = {
  // 原版模板字体（普惠体）→ 内置 Noto Sans SC（OFL）
  'fonts/AlibabaPuHuiTi-2-45-Light.otf': 'Noto Sans SC',
  'fonts/AlibabaPuHuiTi-2-85-Bold.otf': 'Noto Sans SC',
  'AlibabaPuHuiTi-2-45-Light': 'Noto Sans SC',
  'AlibabaPuHuiTi-2-85-Bold': 'Noto Sans SC',
  // Roboto 模板名（原版 config/fonts）→ 内置 Roboto
  'fonts/Roboto-Regular.ttf': 'Roboto',
  'fonts/Roboto-Bold.ttf': 'Roboto',
  'fonts/Roboto-Light.ttf': 'Roboto',
  'fonts/Roboto-Medium.ttf': 'Roboto',
};

/// 模板 `font_path` / 字体名 → 内置 family；未命中返回回退 family。
String resolveFontFamily(String templateFont) {
  final t = templateFont.trim();
  if (FontRepository.builtInFamilies.contains(t)) return t;
  final mapped = _alias[t];
  if (mapped != null) return mapped;
  // 大小写不敏感的 stem 匹配（用户自定义字体名兼容）
  final stem = _stem(t);
  for (final entry in _alias.entries) {
    if (_stem(entry.key) == stem) return entry.value;
  }
  return FontRepository.fallbackFamily;
}

String _stem(String s) {
  final p = s.replaceAll('\\', '/').split('/').last;
  final dot = p.lastIndexOf('.');
  return (dot < 0 ? p : p.substring(0, dot)).toLowerCase();
}
