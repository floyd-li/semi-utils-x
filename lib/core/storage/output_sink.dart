// OutputSink：导出写出（00 §3.1：桌面目录 / 移动相册+分享）。
// 命名：{stem}{suffix}.{ext}；冲突策略三选一（覆盖 / 跳过 / 重命名 _1..）。

import 'dart:io';
import 'dart:typed_data';

enum ConflictStrategy { overwrite, skip, rename }

class OutputResult {
  const OutputResult(this.path, {this.skipped = false});

  final String path;
  final bool skipped;
}

abstract interface class OutputSink {
  Future<OutputResult> write(Uint8List bytes, String displayName);
}

/// 桌面目录写出。
class DirectoryOutputSink implements OutputSink {
  DirectoryOutputSink(
    this.directory, {
    this.suffix = '_wm',
    this.strategy = ConflictStrategy.rename,
    String? extension,
  }) : extension = extension ?? '';

  final Directory directory;
  final String suffix;
  final ConflictStrategy strategy;
  final String extension;

  @override
  Future<OutputResult> write(Uint8List bytes, String displayName) async {
    if (!directory.existsSync()) {
      directory.createSync(recursive: true);
    }
    final stem = _stem(displayName);
    final ext = extension.isNotEmpty
        ? extension
        : _extOf(displayName) ?? 'jpg';
    final base = '$stem$suffix.$ext';
    final target = File('${directory.path}/$base');

    switch (strategy) {
      case ConflictStrategy.overwrite:
        await target.writeAsBytes(bytes);
        return OutputResult(target.path);
      case ConflictStrategy.skip:
        if (target.existsSync()) {
          return OutputResult(target.path, skipped: true);
        }
        await target.writeAsBytes(bytes);
        return OutputResult(target.path);
      case ConflictStrategy.rename:
        var candidate = target;
        var n = 1;
        while (candidate.existsSync()) {
          candidate = File('${directory.path}/${stem}_$n$suffix.$ext');
          n++;
        }
        await candidate.writeAsBytes(bytes);
        return OutputResult(candidate.path);
    }
  }

  String _stem(String displayName) {
    final normalized = displayName.replaceAll(r'\', '/');
    final name = normalized.substring(normalized.lastIndexOf('/') + 1);
    final dot = name.lastIndexOf('.');
    return dot < 0 ? name : name.substring(0, dot);
  }

  String? _extOf(String displayName) {
    final dot = displayName.lastIndexOf('.');
    if (dot < 0 || dot == displayName.length - 1) return null;
    return displayName.substring(dot + 1).toLowerCase();
  }
}


