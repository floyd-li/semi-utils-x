// 水印条族模板解析/回写（W7 可视化编辑器数据层）。
// 原则（03 §1）：可视化编辑器只覆盖 watermark 节点族；文档其余节点
// 原样透传；未知参数键不丢。颜色仅编辑 名称/hex 形态，其余原样保留。

import 'dart:convert';

/// 水印条文本段（rich_text / multi_rich_text.text_segments 的统一视图）。
class TextSegment {
  const TextSegment({
    required this.text,
    this.color,
    this.fontPath,
    this.isBold,
    this.height,
  });

  final String text;
  final String? color; // 名称或 #RRGGBB；元组等异形原样透传
  final String? fontPath;
  final bool? isBold;
  final dynamic height; // 数值或表达式字符串

  TextSegment copyWith({
    String? text,
    String? color,
    String? fontPath,
    bool? isBold,
    Object? height = _unset,
  }) =>
      TextSegment(
        text: text ?? this.text,
        color: color ?? this.color,
        fontPath: fontPath ?? this.fontPath,
        isBold: isBold ?? this.isBold,
        height: height == _unset ? this.height : height,
      );

  Map<String, dynamic> toJson({required bool preserveKeys}) => {
        'text': text,
        if (color != null) 'color': color,
        if (fontPath != null) 'font_path': fontPath,
        if (isBold != null) 'is_bold': isBold,
        if (height != null) 'height': height,
      };

  static TextSegment fromJson(Map<String, dynamic> j) => TextSegment(
        text: j['text']?.toString() ?? '',
        color: j['color']?.toString(),
        fontPath: j['font_path']?.toString(),
        isBold: j['is_bold'] is bool ? j['is_bold'] as bool : null,
        height: j['height'],
      );
}

const Object _unset = Object();

/// 槽位类型。
enum WmSlotKind { text, logo }

/// 4 文本槽固定顺序（示意网格）。
const wmTextSlotKeys = [
  'left_top',
  'left_bottom',
  'right_top',
  'right_bottom',
];

/// 3 Logo 槽。
const wmLogoSlotKeys = ['left_logo', 'right_logo', 'center_logo'];

/// 槽视图：rich_text 单段或多段统一为段列表。
class WmTextSlot {
  const WmTextSlot({required this.key, required this.segments});

  final String key;
  final List<TextSegment> segments;
}

/// 解析结果。
class WatermarkParseResult {
  const WatermarkParseResult.ok({
    required this.model,
    required this.fullDoc,
    required this.nodeIndex,
  })  : ok = true,
        error = null;

  const WatermarkParseResult.fail(this.error)
      : ok = false,
        model = null,
        fullDoc = null,
        nodeIndex = -1;

  final bool ok;
  final String? error;
  final WatermarkModel? model;
  final List<dynamic>? fullDoc; // 完整节点数组（回写底稿）
  final int nodeIndex; // watermark 节点下标
}

/// watermark 节点的结构化视图（其余节点键透传）。
class WatermarkModel {
  WatermarkModel({
    required this.raw,
    required this.slots,
  });

  /// watermark 节点原始 Map（编辑直接作用其上；未知键保留）。
  final Map<String, dynamic> raw;

  /// 4 文本槽（可能为空段 = 槽不存在）。
  final Map<String, WmTextSlot> slots;

  // ---- 条外观（raw 便捷访问） ----

  String? get barColor => raw['color']?.toString();
  set barColor(String? v) =>
      v == null ? raw.remove('color') : raw['color'] = v;

  String? get delimiterColor => raw['delimiter_color']?.toString();
  set delimiterColor(String? v) =>
      v == null ? raw.remove('delimiter_color') : raw['delimiter_color'] = v;

  String? get rightAlignment => raw['right_alignment']?.toString();
  set rightAlignment(String? v) => v == null
      ? raw.remove('right_alignment')
      : raw['right_alignment'] = v;

  /// Logo 槽表达式（left_logo/right_logo/center_logo）。
  String? logo(String key) => raw[key]?.toString();
  void setLogo(String key, String? expr) =>
      expr == null || expr.isEmpty ? raw.remove(key) : raw[key] = expr;

  /// 回写段列表到 raw（保持原节点形态：单段 rich_text / 多段 multi_rich_text）。
  void writeSlot(String key, List<TextSegment> segments) {
    if (segments.isEmpty) {
      raw.remove(key);
      return;
    }
    final existing = raw[key];
    final isMulti = existing is Map && existing['text_segments'] is List;
    if (isMulti) {
      final node = existing.cast<String, dynamic>();
      node['text_segments'] = [
        for (final s in segments) s.toJson(preserveKeys: true),
      ];
      // multi_rich_text 的段级 height 存在段内；节点级 height 透传不动
    } else {
      final node = existing is Map
          ? existing.cast<String, dynamic>()
          : <String, dynamic>{'processor_name': 'rich_text'};
      final first = segments.first;
      node['text'] = first.text;
      if (first.color != null) node['color'] = first.color;
      if (first.fontPath != null) node['font_path'] = first.fontPath;
      if (first.isBold != null) node['is_bold'] = first.isBold;
      if (first.height != null) node['height'] = first.height;
      raw[key] = node;
    }
  }

  /// 读槽（不存在/无段 → 空槽）。
  static WmTextSlot readSlot(Map<String, dynamic> raw, String key) {
    final node = raw[key];
    if (node is Map) {
      final segsRaw = node['text_segments'];
      if (segsRaw is List) {
        return WmTextSlot(
          key: key,
          segments: [
            for (final s in segsRaw)
              if (s is Map) TextSegment.fromJson(s.cast<String, dynamic>()),
          ],
        );
      }
      if (node['text'] != null) {
        return WmTextSlot(key: key, segments: [
          TextSegment(
            text: node['text'].toString(),
            color: node['color']?.toString(),
            fontPath: node['font_path']?.toString(),
            isBold: node['is_bold'] is bool ? node['is_bold'] as bool : null,
            height: node['height'],
          ),
        ]);
      }
    }
    return WmTextSlot(key: key, segments: const []);
  }

  static Map<String, WmTextSlot> _readSlots(Map<String, dynamic> raw) => {
        for (final k in wmTextSlotKeys) k: readSlot(raw, k),
      };

  /// 解析模板 JSON 文本。仅当存在 watermark 节点时成功。
  static WatermarkParseResult parse(String jsonText) {
    final List<dynamic> doc;
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! List) {
        return const WatermarkParseResult.fail('模板根不是数组');
      }
      doc = decoded;
    } on FormatException catch (e) {
      return WatermarkParseResult.fail('JSON 解析失败：${e.message}');
    }
    for (var i = 0; i < doc.length; i++) {
      final node = doc[i];
      if (node is Map && node['processor_name']?.toString() == 'watermark') {
        final raw = node.cast<String, dynamic>();
        return WatermarkParseResult.ok(
          model: WatermarkModel(raw: raw, slots: _readSlots(raw)),
          fullDoc: doc,
          nodeIndex: i,
        );
      }
    }
    return const WatermarkParseResult.fail('未找到 watermark 节点');
  }

  /// 回写为模板 JSON 文本（compact；与原版资产格式一致）。
  static String serialize(
          WatermarkModel model, List<dynamic> fullDoc, int nodeIndex) =>
      jsonEncode(fullDoc);
}
