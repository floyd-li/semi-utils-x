// 处理器注册表导出（B1 批：11 个非文本处理器）。
// B2 批补齐：rich_text / multi_rich_text / watermark / watermark_with_timestamp /
// alignment / concat（共 17）。

import 'processor.dart';
import 'processors/generators.dart';
import 'processors/geometry.dart';
import 'processors/shape.dart';

/// 全量处理器（17 个——B1 提供 11 个）。
final List<Processor> allProcessors = [
  const SolidColorProcessor(),
  const GradientColorProcessor(),
  const ImageProcessor(),
  const ResizeProcessor(),
  const CropProcessor(),
  const MarginProcessor(),
  const MarginWithRatioProcessor(),
  const RoundedCornerProcessor(),
  const ShadowProcessor(),
  const BlurProcessor(),
  const TrimProcessor(),
];

/// 缺失的处理处理器名（B2 落地清单，注册表完整性自检用）。
const Set<String> pendingProcessors = {
  'rich_text', 'multi_rich_text', 'watermark', 'watermark_with_timestamp',
  'alignment', 'concat',
};
