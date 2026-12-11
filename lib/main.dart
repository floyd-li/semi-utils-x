// LensMark 应用入口：Riverpod + Quiet Frame 主题 + 桌面壳。
// 共享渲染资源（字体/引擎）在首次导出时惰性初始化（export_controller）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/breakpoints.dart';
import 'app/desktop_shell.dart';
import 'app/mobile_flow.dart';
import 'app/state.dart';
import 'design_system/theme.dart';

void main() => runApp(const ProviderScope(child: LensMarkApp()));

class LensMarkApp extends ConsumerWidget {
  const LensMarkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pref = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'LensMark',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        // ignore: deprecated_member_use
        GlobalMaterialLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalWidgetsLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh'), Locale('en')],
      theme: QfTheme.light(),
      darkTheme: QfTheme.dark(),
      themeMode: switch (pref) {
        ThemeModePref.system => ThemeMode.system,
        ThemeModePref.light => ThemeMode.light,
        ThemeModePref.dark => ThemeMode.dark,
      },
      home: LayoutBuilder(
        builder: (context, constraints) => isMobileWidth(constraints.maxWidth)
            ? const MobileFlow()
            : const DesktopShell(),
      ),
    );
  }
}
