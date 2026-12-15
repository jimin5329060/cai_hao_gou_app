import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// uat（预发）环境入口
///
/// 对应 Android flavor `uat`，包名 `com.xkhycaihaogou.app.uat`，
/// 后端地址取 `AppConfig.uatOrigin`。
void main() {
  runCaiHaoGou(AppEnv.uat);
}
