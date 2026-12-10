// LensMark 应用入口（W0 骨架占位）。
// W5 起按 04-ui-design.md 的「Quiet Frame」设计语言实现完整 UI；
// 届时 ProviderScope、主题、路由、本地化在此装配（lib/app/）。

import 'package:material_ui/material_ui.dart';

void main() => runApp(const LensMarkApp());

class LensMarkApp extends StatelessWidget {
  const LensMarkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LensMark',
      theme: ThemeData(useMaterial3: true),
      home: const Scaffold(
        body: Center(child: Text('LensMark · W0')),
      ),
    );
  }
}
