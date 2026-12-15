import 'package:get/get.dart';

import '../../data/services/auth_service.dart';
import '../../data/services/dish_service.dart';
import '../../modules/auth/auth_controller.dart';
import '../../modules/home/home_controller.dart';
import '../network/api_client.dart';

/// 全局依赖初始化
///
/// 在 App 启动时执行一次，注册需要全局共享的实例。
/// `permanent: true` 表示该实例不会被 GetX 的路由回收机制销毁。
class InitialBinding extends Bindings {
  /// 注册全局服务
  ///
  /// 依赖顺序：ApiClient → AuthService / DishService → AuthController / HomeController。
  /// HomeController 用 permanent 常驻，便于后续 MQTT 通知等页面外来源直接
  /// Get.find 调用刷新；后续的 MQTT 客户端也在这里注册。
  @override
  void dependencies() {
    // 网络客户端：所有 service 共用同一个 Dio 实例
    Get.put<ApiClient>(ApiClient(), permanent: true);

    // 业务接口服务
    Get.put<AuthService>(
      AuthService(Get.find<ApiClient>()),
      permanent: true,
    );
    Get.put<DishService>(
      DishService(Get.find<ApiClient>()),
      permanent: true,
    );

    // 页面/流程控制器
    Get.put<AuthController>(
      AuthController(Get.find<AuthService>()),
      permanent: true,
    );
    Get.put<HomeController>(
      HomeController(Get.find<DishService>()),
      permanent: true,
    );
  }
}
