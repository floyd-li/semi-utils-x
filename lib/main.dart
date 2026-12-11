// LensMark 应用入口：Riverpod + Quiet Frame 主题 + 桌面壳。
// 共享渲染资源（字体/引擎）在首次导出时惰性初始化（export_controller）。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')], // zh 随 W8 i18n（flutter_localizations）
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
