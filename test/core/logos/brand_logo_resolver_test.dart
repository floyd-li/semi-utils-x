// BrandLogoResolver 测试（原版 auto_logo 语义：stem 小写子串匹配）。

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/logos/brand_logo_resolver.dart';
import 'package:lensmark/core/template/expressions.dart';

void main() {
  const logos = [
    LogoAsset('apple', 'assets/logos/apple.png'),
    LogoAsset('canon', 'assets/logos/canon.png'),
    LogoAsset('default', 'assets/logos/default.png'),
    LogoAsset('nikon', 'assets/logos/nikon.png'),
    LogoAsset('sony', 'assets/logos/sony.png'),
    LogoAsset('sony_dark', 'assets/logos/sony_dark.png'),
  ];
  const resolver = BrandLogoResolver(logos);

  test('Make 子串匹配', () {
    expect(resolver.resolve('NIKON CORPORATION')?.path,
        'assets/logos/nikon.png');
    expect(resolver.resolve('SONY')?.path, 'assets/logos/sony.png');
    expect(resolver.resolve('Canon')?.path, 'assets/logos/canon.png');
  });

  test('Make 缺失走 default', () {
    expect(resolver.resolve(null)?.path, 'assets/logos/default.png');
  });

  test('无匹配返回 null（槽位留空）', () {
    expect(resolver.resolve('Some Unknown Brand'), isNull);
  });

  test('排序稳定性（sony 先于 sony_dark，与求值器一致）', () {
    final env = resolver.forEnvironment();
    final names = [for (final l in env) l.name];
    expect(names.indexOf('sony'), lessThan(names.indexOf('sony_dark')));
  });

  test('显式 brand 优先于 Make', () {
    expect(
      resolver.resolve('NIKON CORPORATION', brand: 'apple')?.path,
      'assets/logos/apple.png',
    );
  });
}
