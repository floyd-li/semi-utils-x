// Quiet Frame 设计 Token（04 §2）：色彩/形状/间距单一来源。
// 所有颜色经 Token，不硬编码（04 §7）。

import 'dart:ui' show Color;

/// 色彩 Token（语义键 → 暗/亮值）。
class QfColors {
  const QfColors._();

  // Dark（默认）
  static const bgAppDark = Color(0xFF09090B);
  static const bgCanvasDark = Color(0xFF09090B);
  static const surface1Dark = Color(0xFF18181B);
  static const surface2Dark = Color(0xFF27272A);
  static const surface3Dark = Color(0xFF3F3F46);
  static const borderDark = Color(0xFF27272A);
  static const textPrimaryDark = Color(0xFFFAFAFA);
  static const textSecondaryDark = Color(0xFFA1A1AA);
  static const textTertiaryDark = Color(0xFF71717A);
  static const accentDark = Color(0xFFFBBF24); // amber-400
  static const onAccentDark = Color(0xFF18181B);
  static const successDark = Color(0xFF4ADE80);
  static const warningDark = Color(0xFFFBBF24);
  static const errorDark = Color(0xFFF87171);
  static const infoDark = Color(0xFF60A5FA);

  // Light
  static const bgAppLight = Color(0xFFFAFAFA);
  static const bgCanvasLight = Color(0xFFECECEE);
  static const surface1Light = Color(0xFFFFFFFF);
  static const surface2Light = Color(0xFFF4F4F5);
  static const surface3Light = Color(0xFFE4E4E7);
  static const borderLight = Color(0xFFE4E4E7);
  static const textPrimaryLight = Color(0xFF18181B);
  static const textSecondaryLight = Color(0xFF71717A);
  static const textTertiaryLight = Color(0xFFA1A1AA);
  static const accentLight = Color(0xFFB45309); // amber-700（对比度 ≥ 4.5:1）
  static const onAccentLight = Color(0xFFFFFFFF);
  static const successLight = Color(0xFF16A34A);
  static const warningLight = Color(0xFFD97706);
  static const errorLight = Color(0xFFDC2626);
  static const infoLight = Color(0xFF2563EB);
}

/// 形状 Token（04 §2.3）。
class QfRadius {
  const QfRadius._();

  static const double sm = 6;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 20;
}

/// 间距 Token（4 的倍数）。
class QfSpacing {
  const QfSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// 字号/行高/字重（04 §2.2）。
class QfTypography {
  const QfTypography._();

  static const double titleSize = 20;
  static const double headingSize = 16;
  static const double bodySize = 14;
  static const double secondarySize = 13;
  static const double labelSize = 12;
  static const double captionSize = 11;
}
