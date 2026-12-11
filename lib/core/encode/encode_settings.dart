// 导出设置（00 §3.1：JPEG 质量/最大边长/PNG；命名与冲突策略归 OutputSink）。

enum OutputFormat { jpeg, png }

extension OutputFormatFileExt on OutputFormat {
  String get fileExt => switch (this) {
        OutputFormat.jpeg => 'jpg',
        OutputFormat.png => 'png',
      };
}

class EncodeSettings {
  const EncodeSettings({
    this.format = OutputFormat.jpeg,
    this.quality = 90,
    this.chroma420 = true,
    this.maxEdge = 4096,
  });

  /// JPEG 质量 1-100（默认 90，S2 校准的最优体积/质量点）。
  final int quality;

  /// JPEG 4:2:0 色度抽样（对齐原版 Pillow 默认；S2 验证体积 -35%）。
  final bool chroma420;

  /// 最大边长（解码级缩放；null = 原尺寸）。
  final int? maxEdge;

  final OutputFormat format;

  EncodeSettings copyWith({int? quality, bool? chroma420, int? maxEdge}) =>
      EncodeSettings(
        quality: quality ?? this.quality,
        chroma420: chroma420 ?? this.chroma420,
        maxEdge: maxEdge ?? this.maxEdge,
      );
}
