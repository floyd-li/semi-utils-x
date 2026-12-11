// Quiet Frame 主题（04 §2）：暗/亮 ThemeData 装配，全部经 Token。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'tokens.dart';

class QfTheme {
  const QfTheme._();

  static ThemeData dark() => _build(
        bgApp: QfColors.bgAppDark,
        surface1: QfColors.surface1Dark,
        surface2: QfColors.surface2Dark,
        surface3: QfColors.surface3Dark,
        border: QfColors.borderDark,
        textPrimary: QfColors.textPrimaryDark,
        textSecondary: QfColors.textSecondaryDark,
        accent: QfColors.accentDark,
        onAccent: QfColors.onAccentDark,
        error: QfColors.errorDark,
        brightness: Brightness.dark,
      );

  static ThemeData light() => _build(
        bgApp: QfColors.bgAppLight,
        surface1: QfColors.surface1Light,
        surface2: QfColors.surface2Light,
        surface3: QfColors.surface3Light,
        border: QfColors.borderLight,
        textPrimary: QfColors.textPrimaryLight,
        textSecondary: QfColors.textSecondaryLight,
        accent: QfColors.accentLight,
        onAccent: QfColors.onAccentLight,
        error: QfColors.errorLight,
        brightness: Brightness.light,
      );

  static ThemeData _build({
    required Color bgApp,
    required Color surface1,
    required Color surface2,
    required Color surface3,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required Color accent,
    required Color onAccent,
    required Color error,
    required Brightness brightness,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: surface2,
      onSecondary: textPrimary,
      surface: surface1,
      onSurface: textPrimary,
      error: error,
      onError: Brightness.dark == brightness
          ? const Color(0xFF09090B)
          : const Color(0xFFFFFFFF),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgApp,
      fontFamily: 'Roboto',
      // 窗口/面板分隔线统一 hairline
      dividerColor: border,
      
      appBarTheme: AppBarTheme(
        backgroundColor: bgApp,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface1,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QfRadius.lg),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface2,
        hintStyle: TextStyle(color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QfRadius.md),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QfRadius.md),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QfRadius.md),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          minimumSize: const Size(0, 36),
          textStyle: const TextStyle(fontSize: QfTypography.labelSize, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QfRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: border),
          minimumSize: const Size(0, 36),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(QfRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: const TextStyle(fontSize: QfTypography.labelSize),
        ),
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
      tabBarTheme: TabBarThemeData(
        labelColor: accent,
        unselectedLabelColor: textSecondary,
        indicatorColor: accent,
      ),
    );
  }
}
