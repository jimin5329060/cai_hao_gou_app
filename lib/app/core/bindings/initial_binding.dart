import 'package:get/get.dart';

import '../../data/services/auth_service.dart';
import '../../data/services/dish_service.dart';
import '../../modules/auth/auth_controller.dart';
import '../../modules/home/home_controller.dart';
import '../../modules/profile/profile_controller.dart';
import '../mqtt/mqtt_service.dart';
import '../network/api_client.dart';

/// 全局依赖初始化
///
/// 在 App 启动时执行一次，注册需要全局共享的实例。
/// `permanent: true` 表示该实例不会被 GetX 的路由回收机制销毁。
class InitialBinding extends Bindings {
  /// 注册全局服务
  ///
  /// 依赖顺序：ApiClient → AuthService / DishService → AuthController / HomeController
  /// / ProfileController → MqttService。
  /// HomeController 用 permanent 常驻，便于 MQTT 通知到达时直接调用其
  /// refreshDishes 刷新列表；ProfileController 常驻以便启动即读取版本号，
  /// 并把资料修改结果同步回 AuthController；MqttService 把刷新回调注入自身，
  /// 收到后端菜品变更通知后触发刷新，启动即自动订阅（受 MQTT_ENABLED 开关控制）。
  @override
  void dependencies() {
    // 网络客户端：所有 service 共用同一个 Dio 实例
    Get.put<ApiClient>(ApiClient(), permanent: true);

    // 业务接口服务
    Get.put<AuthService>(AuthService(Get.find<ApiClient>()), permanent: true);
    Get.put<DishService>(DishService(Get.find<ApiClient>()), permanent: true);

    // 页面/流程控制器
    final AuthController authController = Get.put<AuthController>(
      AuthController(Get.find<AuthService>()),
      permanent: true,
    );
    final HomeController homeController = Get.put<HomeController>(
      HomeController(Get.find<DishService>()),
      permanent: true,
    );
    // 「我的」页面控制器：负责昵称修改、头像上传与版本号读取
    Get.put<ProfileController>(
      ProfileController(Get.find<AuthService>(), authController),
      permanent: true,
    );

    // MQTT 实时通知：收到菜品变更消息后调用首页控制器的刷新方法
    Get.put<MqttService>(
      MqttService(onDishUpdated: homeController.refreshDishes),
      permanent: true,
    );
  }
}
