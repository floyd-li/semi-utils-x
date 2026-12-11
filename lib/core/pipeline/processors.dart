// 处理器注册表导出（17 个处理器全部注册，与原版一致）。

import 'processor.dart';
import 'processors/generators.dart';
import 'processors/geometry.dart';
import 'processors/mergers.dart';
import 'processors/shape.dart';
import 'processors/text.dart';
import 'processors/watermark.dart';

/// 全量处理器（17 个）。
final List<Processor> allProcessors = [
  const SolidColorProcessor(),
  const GradientColorProcessor(),
  const ImageProcessor(),
  const RichTextProcessor(),
  const MultiRichTextProcessor(),
  const BlurProcessor(),
  const ResizeProcessor(),
  const CropProcessor(),
  const TrimProcessor(),
  const MarginProcessor(),
  const MarginWithRatioProcessor(),
  const WatermarkProcessor(),
  const WatermarkWithTimestampProcessor(),
  const RoundedCornerProcessor(),
  const ShadowProcessor(),
  const AlignmentProcessor(),
  const ConcatProcessor(),
];
