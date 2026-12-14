import 'package:get/get.dart';

import 'splash_controller.dart';

/// 启动页依赖注入
///
/// 页面被打开时创建控制器，页面销毁时自动回收，避免状态残留。
class SplashBinding extends Bindings {
  /// 注册启动页控制器
  @override
  void dependencies() {
    Get.lazyPut<SplashController>(() => SplashController());
  }
}
