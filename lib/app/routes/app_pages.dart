import 'package:get/get.dart';

import '../modules/address/address_edit_page.dart';
import '../modules/address/address_list_page.dart';
import '../modules/auth/login_page.dart';
import '../modules/auth/register_page.dart';
import '../modules/cart/checkout_page.dart';
import '../modules/main/main_page.dart';
import '../modules/orders/order_list_page.dart';
import '../modules/splash/splash_binding.dart';
import '../modules/splash/splash_page.dart';
import '../modules/webview/webview_page.dart';
import 'app_routes.dart';

/// 路由表
///
/// 每个页面在这里登记：路由名 + 页面组件 + 依赖注入（binding）。
/// 登录态控制器是全局单例（见 InitialBinding），因此登录/注册/首页无需单独 binding。
class AppPages {
  // 私有构造：本类只提供静态成员，禁止实例化
  AppPages._();

  /// 全部页面注册表
  static final List<GetPage<dynamic>> pages = <GetPage<dynamic>>[
    GetPage<dynamic>(
      name: AppRoutes.splash,
      page: () => const SplashPage(),
      binding: SplashBinding(),
    ),
    GetPage<dynamic>(name: AppRoutes.login, page: () => const LoginPage()),
    GetPage<dynamic>(
      name: AppRoutes.register,
      page: () => const RegisterPage(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.home,
      // 登录后的主框架：内含「首页」「购物车」「我的」三个底部导航 Tab
      page: () => const MainPage(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.checkout,
      page: () => const CheckoutPage(),
    ),
    // 我的订单：结算成功后会跳转到这里，也可从「我的」页面进入
    GetPage<dynamic>(
      name: AppRoutes.orders,
      page: () => const OrderListPage(),
    ),
    // 收货地址列表：管理态从「我的」进入；结算页以 arguments 传 selectMode=true 进入选择态
    GetPage<dynamic>(
      name: AppRoutes.address,
      page: () => const AddressListPage(),
    ),
    // 新增 / 编辑收货地址
    GetPage<dynamic>(
      name: AppRoutes.addressEdit,
      page: () => const AddressEditPage(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.agreement,
      // 协议网页：从 arguments 读取标题与地址（ProfilePage 跳转时传入）
      page: () {
        final Map<String, String> args =
            (Get.arguments as Map<String, dynamic>?)?.cast<String, String>() ??
            <String, String>{};
        return WebViewPage(
          title: args['title'] ?? '协议',
          url: args['url'] ?? '',
        );
      },
    ),
  ];
}
