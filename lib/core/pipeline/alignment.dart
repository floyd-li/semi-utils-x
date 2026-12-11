// 对齐枚举（原版 processor/types.py 语义：start/center/end + 方向别名）。
// 别名归一：top/left → start、middle → center、bottom/right → end。

enum AlignmentKind { start, center, end }

/// 按名解析（大小写不敏感，含别名；未识别返回 [fallback]）。
AlignmentKind parseAlignment(String? raw, AlignmentKind fallback) =>
    _parse(raw) ?? fallback;

/// 可空解析（multi_rich_text 的 text_alignment 缺省时保持 null，
/// 交给 concat 的自身默认）。
AlignmentKind? parseAlignmentOrNull(String? raw) => _parse(raw);

AlignmentKind? _parse(String? raw) {
  switch (raw?.trim().toLowerCase()) {
    case 'start':
    case 'top':
    case 'left':
      return AlignmentKind.start;
    case 'center':
    case 'middle':
      return AlignmentKind.center;
    case 'end':
    case 'bottom':
    case 'right':
      return AlignmentKind.end;
    default:
      return null;
  }
}

/// 原版 mergers._calc_offset：start=0、center=(max-size)~/2、end=max-size。
int calcAlignmentOffset(int size, int maxSize, AlignmentKind alignment) {
  switch (alignment) {
    case AlignmentKind.start:
      return 0;
    case AlignmentKind.center:
      return (maxSize - size) ~/ 2;
    case AlignmentKind.end:
      return maxSize - size;
  }
}
