// LensMark 应用入口：Riverpod + Quiet Frame 主题 + 桌面壳。
// 共享渲染资源（字体/引擎）在首次导出时惰性初始化（export_controller）。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/breakpoints.dart';
import 'app/desktop_shell.dart';
import 'app/mobile_flow.dart';
import 'app/persistence.dart';
import 'app/state.dart';
import 'design_system/theme.dart';

void main() => runApp(const ProviderScope(child: LensMarkApp()));

class LensMarkApp extends ConsumerStatefulWidget {
  const LensMarkApp({super.key});

  @override
  ConsumerState<LensMarkApp> createState() => _LensMarkAppState();
}

class _LensMarkAppState extends ConsumerState<LensMarkApp> {
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    // 生命周期持久化恢复（W6）：进程被杀后重进恢复队列/模板/主题。
    // 不阻塞首帧——后台重读字节后渐进填充。
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_restored) return;
      _restored = true;
      await _restore();
    });
  }

  Future<void> _restore() async {
    try {
      final persistence = AppPersistence();
      final theme = await persistence.loadTheme();
      if (theme != null) {
        ref.read(themeModeProvider.notifier).set(theme);
      }
      final state = await persistence.load();
      if (state == null || !mounted) return;
      ref.read(photoLibraryProvider.notifier).addAll(state.photos);
      // currentPhotoProvider 的 id 语义是 PhotoItem.id（非 assetId）——按 assetId 映射
      final current = state.photos
          .where((PhotoItem p) => p.assetId == state.currentAssetId)
          .firstOrNull;
      ref
          .read(currentPhotoProvider.notifier)
          .select(current?.id ?? state.photos.first.id);
      final template = state.template;
      if (template != null) {
        ref.read(templateSelectionProvider.notifier).select(template);
      }
    } catch (_) {
      // 恢复失败不阻塞应用（新会话）
    }
  }
  @override
  Widget build(BuildContext context) {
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
