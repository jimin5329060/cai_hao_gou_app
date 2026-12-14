import 'package:get/get.dart';

import '../modules/auth/login_page.dart';
import '../modules/auth/register_page.dart';
import '../modules/home/home_page.dart';
import '../modules/splash/splash_binding.dart';
import '../modules/splash/splash_page.dart';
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
    GetPage<dynamic>(
      name: AppRoutes.login,
      page: () => const LoginPage(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.register,
      page: () => const RegisterPage(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.home,
      page: () => const HomePage(),
    ),
  ];
}
