// 可视化/JSON 编辑器共享状态：撤销重做栈 + 与模板选择联动（W7）。
// 编辑动作 → apply → 回写 templateSelectionProvider（预览 120ms 防抖联动）。
// 库中切换模板 → reset（清栈）；编辑器自身回写用 _selfWrite 防循环。

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import 'watermark_model.dart';

const int kMaxUndoDepth = 50;

class TemplateEditorState {
  const TemplateEditorState({
    required this.json,
    this.undo = const [],
    this.redo = const [],
  });

  final String json;
  final List<String> undo; // 之前的快照（栈顶=最近）
  final List<String> redo;

  bool get canUndo => undo.isNotEmpty;
  bool get canRedo => redo.isNotEmpty;
}

class TemplateEditorController extends Notifier<TemplateEditorState> {
  @override
  TemplateEditorState build() {
    // 只 listen 不 watch：selection 变化时重置编辑器，但**不能让编辑器
    // Notifier 随之重建**（watch 会在自身回写时把 undo 栈一并清空）。
    // 自身回写时 next.json == state.json，值比较防循环。
    ref.listen(templateSelectionProvider, (prev, next) {
      if (next == null) return;
      if (next.json == state.json) return;
      state = TemplateEditorState(json: next.json);
    });
    final selection = ref.read(templateSelectionProvider);
    return TemplateEditorState(json: selection?.json ?? '');
  }

  /// 编辑动作（可视化编辑或 JSON 文本改动）。
  void apply(String newJson) {
    if (newJson == state.json) return;
    final undo = [...state.undo, state.json];
    if (undo.length > kMaxUndoDepth) undo.removeAt(0);
    state = TemplateEditorState(json: newJson, undo: undo);
    _writeBack(newJson);
  }

  /// 输入过程中的连续改动合并（如文本框逐字输入）：只压一次栈。
  void applyMerging(String newJson) {
    if (newJson == state.json) return;
    if (state.undo.isEmpty) {
      // 尚无基线：与 apply 相同
      apply(newJson);
      return;
    }
    state = TemplateEditorState(
      json: newJson,
      undo: state.undo,
      redo: const [],
    );
    _writeBack(newJson);
  }

  void undo() {
    if (state.undo.isEmpty) return;
    final undo = [...state.undo];
    final prev = undo.removeLast();
    state = TemplateEditorState(
      json: prev,
      undo: undo,
      redo: [...state.redo, state.json],
    );
    _writeBack(prev);
  }

  void redo() {
    if (state.redo.isEmpty) return;
    final redo = [...state.redo];
    final next = redo.removeLast();
    state = TemplateEditorState(
      json: next,
      undo: [...state.undo, state.json],
      redo: redo,
    );
    _writeBack(next);
  }

  void _writeBack(String json) {
    ref
        .read(templateSelectionProvider.notifier)
        .select(TemplateSelection(name: _currentName(), json: json));
  }

  String _currentName() =>
      ref.read(templateSelectionProvider)?.name ?? '编辑中模板';
}

final templateEditorProvider =
    NotifierProvider<TemplateEditorController, TemplateEditorState>(
        TemplateEditorController.new);

/// 当前模板是否为可可视化编辑的水印条族。
final watermarkParseProvider = Provider<WatermarkParseResult>((ref) {
  final json = ref.watch(templateEditorProvider).json;
  if (json.isEmpty) return const WatermarkParseResult.fail('未选择模板');
  return WatermarkModel.parse(json);
});
