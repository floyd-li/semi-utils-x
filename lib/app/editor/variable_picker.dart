// VariablePicker（04 §2.5）：EXIF 变量分组面板，点击插入模板表达式。
// 分组（03 §3.4）：机身 / 镜头 / 曝光 / 时间 / 文件 / 函数。

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../design_system/tokens.dart';

class ExifVariable {
  const ExifVariable(this.group, this.label, this.expr);

  final String group;
  final String label; // 中文说明
  final String expr; // 插入的模板表达式片段
}

const kExifVariables = [
  // 机身
  ExifVariable('机身', '厂商', '{{ exif.Make|default(\'-\') }}'),
  ExifVariable('机身', '型号', '{{ exif.Model|default(\'-\') }}'),
  ExifVariable('机身', '完整机型名', '{{ exif.CameraModelName|default(\'-\') }}'),
  // 镜头
  ExifVariable('镜头', '镜头型号', '{{ exif.LensModel|default(\'-\') }}'),
  ExifVariable('镜头', '焦距', '{{ exif.FocalLength|default(\'-\') }}'),
  ExifVariable('镜头', '等效焦距',
      '{{ exif.FocalLengthIn35mmFormat|replace(\' \', \'\')|default(\'-\') }}'),
  // 曝光
  ExifVariable('曝光', '光圈', 'f/{{exif.AperatureValue or exif.FNumber|default(\'-\')}}'),
  ExifVariable('曝光', '快门', '{{ exif.ShutterSpeed or exif.ShutterSpeedValue|default(\'-\') }}s'),
  ExifVariable('曝光', 'ISO', 'ISO{{ exif.ISO|default(\'0\') }}'),
  ExifVariable('曝光', '曝光补偿', '{{ exif.ExposureCompensation|default(\'-\') }}'),
  ExifVariable('曝光', '测光模式', '{{ exif.MeteringMode|default(\'-\') }}'),
  // 时间
  ExifVariable('时间', '拍摄日期时间',
      '{{(exif.DateTimeOriginal or exif.CreateDate or exif.DigitalCreationDate or exif.DateCreated or exif.DateTimeCreated or exif.DigitalCreationDateTime|default(\'0\'))[:16]}}'),
  ExifVariable('时间', '日期', '{{ (exif.DateTimeOriginal|default(\'\'))[:10] }}'),
  ExifVariable('时间', '年份', '{{ (exif.DateTimeOriginal|default(\'\'))[:4] }}'),
  // 文件
  ExifVariable('文件', '文件名', '{{ file_name }}'),
  ExifVariable('文件', '路径', '{{ file_path }}'),
  ExifVariable('文件', '目录', '{{ file_dir }}'),
  // 函数
  ExifVariable('函数', '品牌 Logo（自动）', '{{auto_logo()|replace(\'\\\\\', \'/\')}}'),
  ExifVariable('函数', '图宽百分比', '{{vw(1)}}'),
  ExifVariable('函数', '图高百分比', '{{vh(1)}}'),
];

/// 变量选择面板（BottomSheet；[onPick] 返回要插入的表达式片段）。
Future<void> showVariablePicker(BuildContext context,
    ValueChanged<String> onPick) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _VariablePickerSheet(onPick: (expr) {
      Navigator.of(sheetContext).pop();
      onPick(expr);
    }),
  );
}

class _VariablePickerSheet extends StatefulWidget {
  const _VariablePickerSheet({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  State<_VariablePickerSheet> createState() => _VariablePickerSheetState();
}

class _VariablePickerSheetState extends State<_VariablePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = <String, List<ExifVariable>>{};
    for (final v in kExifVariables) {
      if (_query.isNotEmpty &&
          !v.label.contains(_query) &&
          !v.group.contains(_query) &&
          !v.expr.toLowerCase().contains(_query.toLowerCase())) {
        continue;
      }
      groups.putIfAbsent(v.group, () => []).add(v);
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Padding(
          padding: const EdgeInsets.all(QfSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: '搜索变量（机身/镜头/ISO…）',
                        isDense: true,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(QfRadius.md)),
                      ),
                      onChanged: (v) => setState(() => _query = v.trim()),
                    ),
                  ),
                  const SizedBox(width: QfSpacing.sm),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('关闭'),
                  ),
                ],
              ),
              const SizedBox(height: QfSpacing.sm),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: QfSpacing.xs),
                        child: Text(entry.key,
                            style: TextStyle(
                                fontSize: QfTypography.labelSize,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary)),
                      ),
                      for (final v in entry.value)
                        ListTile(
                          dense: true,
                          title: Text(v.label,
                              style: const TextStyle(fontSize: 13)),
                          subtitle: Text(v.expr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  color: scheme.onSurface
                                      .withValues(alpha: 0.6))),
                          onTap: () => widget.onPick(v.expr),
                        ),
                    ],
                    if (groups.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(QfSpacing.lg),
                        child: Center(child: Text('无匹配变量')),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
