import 'package:get/get.dart';

import '../../data/services/auth_service.dart';
import '../../modules/auth/auth_controller.dart';
import '../network/api_client.dart';

/// 全局依赖初始化
///
/// 在 App 启动时执行一次，注册需要全局共享的实例。
/// `permanent: true` 表示该实例不会被 GetX 的路由回收机制销毁。
class InitialBinding extends Bindings {
  /// 注册全局服务
  ///
  /// 依赖顺序：ApiClient → AuthService → AuthController。
  /// 后续的 MQTT 客户端也在这里注册。
  @override
  void dependencies() {
    Get.put<ApiClient>(ApiClient(), permanent: true);
    Get.put<AuthService>(
      AuthService(Get.find<ApiClient>()),
      permanent: true,
    );
    Get.put<AuthController>(
      AuthController(Get.find<AuthService>()),
      permanent: true,
    );
  }
}
