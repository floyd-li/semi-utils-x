// W7 编辑器测试：水印条族解析/回写 roundtrip、撤销重做、联动。
// ignore_for_file: cascade_invocations, avoid_dynamic_calls

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/app/editor/template_editor_controller.dart';
import 'package:lensmark/app/editor/watermark_model.dart';
import 'package:lensmark/app/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _watermarkJson = '''
[
  {
    "left_top": {
      "text_segments": [
        {"text": "{{ exif.CameraModelName|default('-') }}", "color": "black", "is_bold": true}
      ],
      "processor_name": "multi_rich_text"
    },
    "right_bottom": {
      "processor_name": "rich_text",
      "text": "{{(exif.DateTimeOriginal or exif.CreateDate|default('0'))[:16]}}",
      "color": "#242424"
    },
    "right_logo": "{{auto_logo()|replace('\\\\', '/')}}",
    "delimiter_color": "#D8D8D6",
    "color": "white",
    "processor_name": "watermark"
  }
]
''';

void main() {
  group('WatermarkModel 解析', () {
    test('解析 watermark 节点：槽位/外观/Logo', () {
      final r = WatermarkModel.parse(_watermarkJson);
      expect(r.ok, isTrue);
      final m = r.model!;
      expect(m.barColor, 'white');
      expect(m.delimiterColor, '#D8D8D6');
      expect(m.logo('right_logo'), contains('auto_logo'));
      expect(m.slots['left_top']!.segments, hasLength(1));
      expect(m.slots['left_top']!.segments.first.isBold, isTrue);
      expect(m.slots['right_bottom']!.segments, hasLength(1));
      expect(m.slots['left_bottom']!.segments, isEmpty); // 槽不存在
    });

    test('非 watermark 模板 → 失败（退回 JSON 模式）', () {
      final r = WatermarkModel.parse('[{"processor_name":"blur"}]');
      expect(r.ok, isFalse);
      expect(r.error, isNotNull);
    });

    test('非法 JSON → 失败', () {
      expect(WatermarkModel.parse('not json').ok, isFalse);
      expect(WatermarkModel.parse('{}').ok, isFalse); // 根不是数组
    });

    test('roundtrip：不改就序列化 = 原文档语义等价', () {
      final r = WatermarkModel.parse(_watermarkJson);
      final out = WatermarkModel.serialize(r.model!, r.fullDoc!, r.nodeIndex);
      final a = jsonDecode(_watermarkJson);
      final b = jsonDecode(out);
      // JSON 语义等价（键序可能不同）
      expect(b, equals(a));
    });

    test('回写段列表：multi_rich_text 保持形态 + 未知键保留', () {
      final r = WatermarkModel.parse(_watermarkJson);
      final m = r.model!;
      final segs = m.slots['left_top']!.segments;
      m.writeSlot('left_top', [
        segs.first.copyWith(text: 'NEW'),
        const TextSegment(text: 'SEG2', color: '#FF0000'),
      ]);
      final out = WatermarkModel.serialize(m, r.fullDoc!, r.nodeIndex);
      final doc = jsonDecode(out) as List;
      final node = doc.first as Map;
      final slot = node['left_top'] as Map;
      expect(slot['text_segments'], hasLength(2));
      final firstSeg = slot['text_segments'] as List;
      expect((firstSeg.first as Map)['text'], 'NEW');
      // 顶层未知键保留
      expect(node['delimiter_color'], '#D8D8D6');
      expect(node['right_logo'], isNotNull);
    });

    test('回写 rich_text 单段保持节点形态', () {
      final r = WatermarkModel.parse(_watermarkJson);
      final m = r.model!;
      m.writeSlot('right_bottom', [
        m.slots['right_bottom']!.segments.first.copyWith(text: 'CHANGED'),
      ]);
      final doc =
          jsonDecode(WatermarkModel.serialize(m, r.fullDoc!, r.nodeIndex)) as List;
      final slot = (doc.first as Map)['right_bottom'] as Map;
      expect(slot['processor_name'], 'rich_text'); // 形态不变
      expect(slot['text'], 'CHANGED');
      expect(slot.containsKey('text_segments'), isFalse);
    });

    test('空段回写移除槽位', () {
      final r = WatermarkModel.parse(_watermarkJson);
      final m = r.model!;
      m.writeSlot('right_bottom', []);
      final doc =
          jsonDecode(WatermarkModel.serialize(m, r.fullDoc!, r.nodeIndex)) as List;
      expect((doc.first as Map).containsKey('right_bottom'), isFalse);
    });

    test('外观与 Logo 写入', () {
      final r = WatermarkModel.parse(_watermarkJson);
      final m = r.model!;
      m.barColor = '#FFAA00';
      m.delimiterColor = null; // 移除
      m.setLogo('center_logo', '{{auto_logo()}}');
      final doc =
          jsonDecode(WatermarkModel.serialize(m, r.fullDoc!, r.nodeIndex)) as List;
      final node = doc.first as Map;
      expect(node['color'], '#FFAA00');
      expect(node.containsKey('delimiter_color'), isFalse);
      expect(node['center_logo'], '{{auto_logo()}}');
    });
  });

  group('TemplateEditorController 撤销重做', () {
    late ProviderContainer container;
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('apply → undo → redo 往返', () {
      final c = container.read(templateEditorProvider.notifier);
      container.read(templateSelectionProvider.notifier).select(
        const TemplateSelection(name: '标准水印', json: '{"v":1}'),
      );
      expect(container.read(templateEditorProvider).json, '{"v":1}');

      c.apply('{"v":2}');
      c.apply('{"v":3}');
      expect(container.read(templateEditorProvider).json, '{"v":3}');
      expect(container.read(templateEditorProvider).canUndo, isTrue);

      c.undo();
      expect(container.read(templateEditorProvider).json, '{"v":2}');
      c.undo();
      expect(container.read(templateEditorProvider).json, '{"v":1}');
      expect(container.read(templateEditorProvider).canUndo, isFalse);

      c.redo();
      expect(container.read(templateEditorProvider).json, '{"v":2}');
      c.redo();
      expect(container.read(templateEditorProvider).json, '{"v":3}');
      expect(container.read(templateEditorProvider).canRedo, isFalse);
    });

    test('apply 联动回写 templateSelection（预览联动）', () {
      container.read(templateSelectionProvider.notifier).select(
            const TemplateSelection(name: '标准水印', json: '{"a":1}'),
          );
      container.read(templateEditorProvider.notifier).apply('{"a":2}');
      expect(container.read(templateSelectionProvider)?.json, '{"a":2}');
      expect(container.read(templateSelectionProvider)?.name, '标准水印');
    });

    test('库中切换模板 → 编辑器重置（清栈）', () {
      final c = container.read(templateEditorProvider.notifier);
      container.read(templateSelectionProvider.notifier).select(
            const TemplateSelection(name: 'A', json: 'A'),
          );
      c.apply('A2');
      expect(container.read(templateEditorProvider).canUndo, isTrue);

      container.read(templateSelectionProvider.notifier).select(
            const TemplateSelection(name: 'B', json: 'B'),
          );
      final st = container.read(templateEditorProvider);
      expect(st.json, 'B');
      expect(st.canUndo, isFalse); // 清栈
    });

    test('applyMerging 不重复压栈（文本逐字输入场景）', () {
      final c = container.read(templateEditorProvider.notifier);
      container.read(templateSelectionProvider.notifier).select(
            const TemplateSelection(name: 'A', json: 'X'),
          );
      c.apply('X1'); // 压栈一次
      c.applyMerging('X12');
      c.applyMerging('X123');
      final st = container.read(templateEditorProvider);
      expect(st.json, 'X123');
      expect(st.undo.length, 1); // 只有基线一条
      c.undo();
      expect(container.read(templateEditorProvider).json, 'X');
    });
  });
}
