// BrandLogoResolver：品牌（Make）→ Logo 资源匹配（沿用原版 auto_logo 语义）。
// 清单由上层注入（AssetManifest 枚举 assets/logos/，core 不做 asset 依赖）；
// 匹配规则与 ExpressionEnv 的 auto_logo 完全一致（stem 小写子串）。

import '../template/expressions.dart';

class BrandLogoResolver {
  const BrandLogoResolver(this.logos);

  /// Logo 清单（name = 文件 stem，path = 运行时可解析路径）。
  final List<LogoAsset> logos;

  /// 按 Make（或显式 brand）解析 Logo；无匹配返回 null（槽位留空）。
  LogoAsset? resolve(String? make, {String? brand}) {
    final b = (brand ?? make ?? 'default').toLowerCase();
    for (final logo in _sorted()) {
      if (b.contains(logo.name.toLowerCase())) return logo;
    }
    return null;
  }

  /// 求值环境用的清单（确定性排序，与求值器内排序一致）。
  List<LogoAsset> forEnvironment() => _sorted();

  List<LogoAsset> _sorted() => [...logos]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
