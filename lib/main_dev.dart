import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// dev（开发）环境入口
///
/// 对应 Android flavor `dev`，包名 `com.xkhycaihaogou.app.dev`，
/// 后端地址默认走备案域名 https://dev-api.jfyqlgc.cn（HTTPS 反代到 dev 实例），
/// 可用 API_ORIGIN 临时覆盖为其它后端地址。
void main() {
  runCaiHaoGou(AppEnv.dev);
}
