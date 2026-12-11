// LensMark 应用入口：Riverpod + Quiet Frame 主题 + 桌面壳。
// 移动三步流（< 800px）随 W6 接入；当前断点仅区分检查器显隐。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/desktop_shell.dart';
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
      theme: QfTheme.light(),
      darkTheme: QfTheme.dark(),
      themeMode: switch (pref) {
        ThemeModePref.system => ThemeMode.system,
        ThemeModePref.light => ThemeMode.light,
        ThemeModePref.dark => ThemeMode.dark,
      },
      home: const DesktopShell(),
    );
  }
}
