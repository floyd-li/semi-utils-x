// 模板库服务：内置模板装载（assets/templates）。
// 加载暴露为 FutureProvider（模板库列表 UI 与测试可注入 override）。

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TemplateEntry {
  const TemplateEntry({required this.id, required this.name, required this.json});

  final String id;
  final String name;
  final String json;
}

class TemplateLibrary {
  const TemplateLibrary();

  /// 内置模板 ID → 显示名（原版 7 模板的中文文件名）。
  static const Map<String, String> builtIn = {
    'standard1': '标准水印',
    'standard2': '标准水印2',
    'nikon_blur': '尼康专用背景模糊',
    'blur': '背景模糊',
    'normal1': '右下角参数',
    'folder_timestamp': '文件夹名+右下角参数',
    'center_logo': 'logo居中',
  };

  static Future<TemplateEntry> loadBuiltIn(String id) async {
    final name = builtIn[id] ?? id;
    final json = await rootBundle.loadString('assets/templates/$name.json');
    return TemplateEntry(id: id, name: name, json: json);
  }

  static Future<List<TemplateEntry>> loadAllBuiltIn() async {
    final entries = <TemplateEntry>[];
    for (final id in builtIn.keys) {
      entries.add(await loadBuiltIn(id));
    }
    return entries;
  }
}

/// 内置模板列表（AsyncValue；UI watch / 测试 override）。
final builtInTemplatesProvider = FutureProvider<List<TemplateEntry>>(
  (ref) => TemplateLibrary.loadAllBuiltIn(),
);
