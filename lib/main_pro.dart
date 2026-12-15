import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// pro（正式）环境入口
///
/// 对应 Android flavor `pro`，包名 `com.xkhycaihaogou.app`，
/// 后端地址取 `AppConfig.prodOrigin`。
void main() {
  runCaiHaoGou(AppEnv.prod);
}
