import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// dev（开发）环境入口
///
/// 对应 Android flavor `dev`，包名 `com.xkhycaihaogou.app.dev`，
/// 后端地址默认走服务器公网 http://134.175.61.58:8003（备案期间的临时方案），
/// 可用 API_ORIGIN 临时覆盖为其它后端地址。
void main() {
  runCaiHaoGou(AppEnv.dev);
}
