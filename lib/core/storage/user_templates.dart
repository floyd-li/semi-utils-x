// 用户模板库：保存/读取/删除（core/storage；JSON 文本存储于应用文档目录）。
// 内置模板只读——编辑内置模板自动创建「名称 — 副本」（04 §6）。

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';


/// 用户模板目录（AppDocument/user_templates；当前用系统临时目录代替
/// path_provider——迁移点已隔离：子类可覆盖 [userTemplatesDir]）。
Directory defaultUserTemplatesDir() {
  final dir = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}LensMark${Platform.pathSeparator}user_templates');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return dir;
}

/// 用户模板条目（id = 文件名 stem）。
class UserTemplate {
  const UserTemplate({required this.id, required this.name, required this.json});

  final String id;
  final String name;
  final String json;
}

class UserTemplatesNotifier extends Notifier<List<UserTemplate>> {
  /// 目录（子类可覆盖实现测试隔离）。
  Directory userTemplatesDir() => defaultUserTemplatesDir();

  @override
  List<UserTemplate> build() {
    _load();
    return const [];
  }

  void _load() {
    final dir = userTemplatesDir();
    final list = <UserTemplate>[];
    for (final f in dir.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      try {
        list.add(UserTemplate(
          id: f.uri.pathSegments.last.replaceAll('.json', ''),
          name: f.uri.pathSegments.last.replaceAll('.json', ''),
          json: f.readAsStringSync(),
        ));
      } on FileSystemException {
        continue;
      }
    }
    list.sort((a, b) => a.name.compareTo(b.name));
    state = list;
  }

  /// 保存（新建或覆盖同 id）。
  Future<UserTemplate> save(String name, String json) async {
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final id = '${safe}_${DateTime.now().millisecondsSinceEpoch}';
    final file = File('${userTemplatesDir().path}/$id.json');
    await file.writeAsString(json);
    final entry = UserTemplate(id: id, name: name, json: json);
    _load();
    return entry;
  }

  Future<void> delete(String id) async {
    final file = File('${userTemplatesDir().path}/$id.json');
    if (file.existsSync()) file.deleteSync();
    _load();
  }
}

final userTemplatesProvider =
    NotifierProvider<UserTemplatesNotifier, List<UserTemplate>>(
        UserTemplatesNotifier.new);

/// 从内置模板派生副本名（04 §6：自动创建「名称 — 副本」）。
String deriveCopyName(String builtInName) => '$builtInName — 副本';
