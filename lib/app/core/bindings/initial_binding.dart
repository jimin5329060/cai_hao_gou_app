import 'package:get/get.dart';

import '../../data/services/address_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/cart_service.dart';
import '../../data/services/customer_service_service.dart';
import '../../data/services/dish_service.dart';
import '../../data/services/order_service.dart';
import '../../modules/address/address_controller.dart';
import '../../modules/auth/auth_controller.dart';
import '../../modules/cart/cart_controller.dart';
import '../../modules/customer_service/customer_service_controller.dart';
import '../../modules/expense/expense_controller.dart';
import '../../modules/expense/expense_service.dart';
import '../../modules/home/home_controller.dart';
import '../../modules/orders/order_controller.dart';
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
  /// 依赖顺序：ApiClient → AuthService / DishService / CartService / OrderService /
  /// AddressService / CustomerServiceService →
  /// AuthController / HomeController / CartController / OrderController /
  /// AddressController / CustomerServiceController / ProfileController → MqttService。
  /// HomeController 用 permanent 常驻，便于 MQTT 通知到达时直接调用其
  /// refreshDishes 刷新列表；CartController 常驻并在登录态变化时自动拉取或清空
  /// 当前账号的服务端购物车；OrderController 常驻并保存当前账号订单列表，
  /// 登录态变化时清空避免串号；AddressController 常驻供地址列表与结算页共享；
  /// CustomerServiceController 常驻以维持客服 WebSocket 长连接、实时更新未读角标；
  /// ProfileController 常驻以便启动即读取版本号，并把资料修改结果同步回 AuthController；
  /// MqttService 把刷新回调注入自身，收到后端菜品变更通知后触发刷新，
  /// 启动即自动订阅（受 MQTT_ENABLED 开关控制）。
  @override
  void dependencies() {
    // 网络客户端：所有 service 共用同一个 Dio 实例
    Get.put<ApiClient>(ApiClient(), permanent: true);

    // 业务接口服务
    Get.put<AuthService>(AuthService(Get.find<ApiClient>()), permanent: true);
    Get.put<DishService>(DishService(Get.find<ApiClient>()), permanent: true);
    Get.put<CartService>(CartService(Get.find<ApiClient>()), permanent: true);
    Get.put<OrderService>(OrderService(Get.find<ApiClient>()), permanent: true);
    // 收货地址接口服务
    Get.put<AddressService>(
      AddressService(Get.find<ApiClient>()),
      permanent: true,
    );
    // 在线客服接口服务：供全局常驻客服控制器使用（会话、消息、上传、WS 票据）
    Get.put<CustomerServiceService>(
      CustomerServiceService(Get.find<ApiClient>()),
      permanent: true,
    );
    // 买菜支出记录（独立记账模块）：与电商接口并列，共用同一个 Dio 实例
    Get.put<ExpenseService>(
      ExpenseService(Get.find<ApiClient>()),
      permanent: true,
    );

    // 页面/流程控制器
    final AuthController authController = Get.put<AuthController>(
      AuthController(Get.find<AuthService>()),
      permanent: true,
    );
    final HomeController homeController = Get.put<HomeController>(
      HomeController(Get.find<DishService>()),
      permanent: true,
    );
    // 购物车控制器：常驻，登录态变化时自动拉取/清空当前账号购物车副本
    final CartController cartController = Get.put<CartController>(
      CartController(Get.find<CartService>()),
      permanent: true,
    );
    // 订单控制器：常驻，登录态变化时清空旧账号订单，进入「我的订单」时按需拉取
    final OrderController orderController = Get.put<OrderController>(
      OrderController(Get.find<OrderService>()),
      permanent: true,
    );
    // 收货地址控制器：常驻，供「我的-收货地址」与结算页选地址共享；登录态变化时同步
    final AddressController addressController = Get.put<AddressController>(
      AddressController(Get.find<AddressService>()),
      permanent: true,
    );
    // 在线客服控制器：常驻，供底部「在线客服」Tab 与未读角标共享；
    // 登录后建立客服 WebSocket 长连接，退出登录时自动释放并清空会话状态
    final CustomerServiceController customerServiceController =
        Get.put<CustomerServiceController>(
          CustomerServiceController(
            Get.find<CustomerServiceService>(),
            Get.find<OrderService>(),
          ),
          permanent: true,
        );
    // 登录、注册、冷启动恢复、退出登录都通过 currentUser 变化统一驱动购物车、订单、地址与客服会话同步
    ever(authController.currentUser, (dynamic user) {
      cartController.onUserChanged(user);
      orderController.onUserChanged(user);
      addressController.onUserChanged(user);
      customerServiceController.onUserChanged(user);
    });
    // 买菜支出记录控制器：常驻，记账页首次构建时拉取当前账号记录
    Get.put<ExpenseController>(
      ExpenseController(Get.find<ExpenseService>()),
      permanent: true,
    );
    // 「我的」页面控制器：负责昵称修改、头像上传与版本号读取
    Get.put<ProfileController>(
      ProfileController(Get.find<AuthService>(), authController),
      permanent: true,
    );

    // MQTT 实时通知：菜品上架/编辑/下架后，同时刷新首页菜品列表与购物车，
    // 让购物车中的实时价格、上下架状态立刻同步（未登录时不请求购物车接口）
    Future<void> refreshDishData() async {
      await Future.wait(<Future<void>>[
        homeController.refreshDishes(),
        if (authController.currentUser.value != null) cartController.loadCart(),
      ]);
    }

    Get.put<MqttService>(
      MqttService(onDishUpdated: refreshDishData),
      permanent: true,
    );
  }
}
