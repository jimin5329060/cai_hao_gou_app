import 'app/bootstrap.dart';
import 'app/core/config/app_config.dart';

/// dev（开发）环境入口
///
/// 对应 Android flavor `dev`，包名 `com.caihaogou.app.dev`，
/// 后端地址默认 https://dev-api.jfyqlgc.cn，可用 API_ORIGIN 临时覆盖为本地后端。
void main() {
  runCaiHaoGou(AppEnv.dev);
}
