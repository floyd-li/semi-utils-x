// FontRepository：内置字体注册与 dart:ui 装载。
// W2：Roboto（Apache-2.0，随包）先行；Inter / Noto Sans SC（OFL）W3 渲染联调引入。
// 用户字体（P1）：字体目录字节装载走同一 loadFontFromList 路径。

import 'dart:typed_data';

import 'dart:ui' show loadFontFromList;

class FontSpec {
  const FontSpec(this.family, this.assetPath);

  final String family;
  final String assetPath;
}

class FontRepository {
  FontRepository();

  static const fallbackFamily = 'Noto Sans SC';

  static const List<FontSpec> builtIn = [
    FontSpec('Roboto', 'assets/fonts/Roboto-Regular.ttf'),
    FontSpec('Roboto Bold', 'assets/fonts/Roboto-Bold.ttf'),
    FontSpec('Noto Sans SC', 'assets/fonts/NotoSansSC-Regular.otf'),
    FontSpec('Noto Sans SC Bold', 'assets/fonts/NotoSansSC-Bold.otf'),
  ];

  static const Set<String> builtInFamilies = {
    'Roboto',
    'Roboto Bold',
    'Inter',
    'Noto Sans SC',
  };

  final Map<String, Uint8List> _loaded = {};

  /// 装载一个字体（幂等）；字节由调用方提供（asset 或用户文件）。
  Future<void> load(String family, Uint8List bytes) async {
    if (_loaded.containsKey(family)) return;
    await loadFontFromList(bytes, fontFamily: family);
    _loaded[family] = bytes;
  }

  bool isLoaded(String family) => _loaded.containsKey(family);

  /// 装载全部内置字体（asset 字节由上层注入，保持 core 无 asset 依赖）。
  Future<void> loadBuiltIn(
      Future<Uint8List> Function(String assetPath) assetLoader) async {
    for (final spec in builtIn) {
      await load(spec.family, await assetLoader(spec.assetPath));
    }
  }
}
