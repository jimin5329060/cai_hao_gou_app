import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// 默认入口（dev 环境）
///
/// 正常开发请使用 flavor 入口：
/// - lib/main_dev.dart（开发）
/// - lib/main_uat.dart（预发）
/// - lib/main_pro.dart（正式）
///
/// 本文件保留给不带 flavor 的 `flutter run`，或需要
/// `--dart-define=ENV=...` 临时指定环境的场景。
void main() {
  runCaiHaoGou(
    AppEnv.parse(const String.fromEnvironment('ENV', defaultValue: 'dev')),
  );
}
