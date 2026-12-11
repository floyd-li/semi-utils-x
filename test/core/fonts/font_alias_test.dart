// 字体别名解析测试（03 §5：普惠体名 → 内置字体；stem 兼容；回退）。

import 'package:flutter_test/flutter_test.dart';
import 'package:lensmark/core/fonts/font_alias.dart';

void main() {
  test('原版模板路径（fonts/…otf）→ Noto Sans SC', () {
    expect(resolveFontFamily('fonts/AlibabaPuHuiTi-2-45-Light.otf'),
        'Noto Sans SC');
    expect(resolveFontFamily('fonts/AlibabaPuHuiTi-2-85-Bold.otf'),
        'Noto Sans SC');
  });

  test('裸字体名同样映射', () {
    expect(resolveFontFamily('AlibabaPuHuiTi-2-85-Bold'), 'Noto Sans SC');
  });

  test('Roboto 模板名 → 内置 Roboto', () {
    expect(resolveFontFamily('fonts/Roboto-Regular.ttf'), 'Roboto');
    expect(resolveFontFamily('fonts/Roboto-Bold.ttf'), 'Roboto');
  });

  test('stem 大小写不敏感', () {
    expect(resolveFontFamily('FONTS/ALIBABAPUHUITI-2-85-BOLD.OTF'),
        'Noto Sans SC');
    expect(resolveFontFamily('fonts/roboto-bold.ttf'), 'Roboto');
  });

  test('内置 family 直通', () {
    expect(resolveFontFamily('Roboto'), 'Roboto');
    expect(resolveFontFamily('Noto Sans SC'), 'Noto Sans SC');
  });

  test('未知字体回退（槽位仍可渲染）', () {
    expect(resolveFontFamily('fonts/UnknownFont.ttf'), 'Noto Sans SC');
  });
}
