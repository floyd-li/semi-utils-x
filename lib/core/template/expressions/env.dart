// 表达式求值环境（S7 定稿：Logo 清单注入，求值器零文件 I/O）。
// vars：exif / file_path / file_dir / filename（03 §3.1）。

/// Logo 资源条目（name 为文件 stem，path 为运行时可解析资源路径）。
class LogoAsset {
  const LogoAsset(this.name, this.path);

  final String name;
  final String path;
}

/// 求值环境：变量 + Logo 清单。
class ExpressionEnv {
  const ExpressionEnv({required this.vars, this.logos = const []});

  final Map<String, Object?> vars;
  final List<LogoAsset> logos;

  static const empty = ExpressionEnv(vars: {});

  ExpressionEnv withVars(Map<String, Object?> vars) =>
      ExpressionEnv(vars: vars, logos: logos);
}
